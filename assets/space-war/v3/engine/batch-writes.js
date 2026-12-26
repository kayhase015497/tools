/* batch-writes.js — v3 build 65：合併零碎的 queue.writeBuffer
 *
 * ① mergeRanges：同一個參數區塊裡分散的幾段更新，併成一段寫（寫入次數約減半，永遠開啟）
 * ② batchWrites：整幀的小寫入收集起來一次上傳（預設關閉，效能測試會開關各跑一次比較；網址 ?wb=1 強制開）
 *
 * Three.js 每個物件的矩陣、材質參數都各寫一次（座艙視角每幀五、六百次，多半只有幾十個位元組）。
 * Firefox 每次 writeBuffer 都要跨程序傳遞，累積起來一幀要好幾毫秒，而且不算在主執行緒的時間裡。
 * 做法：先抄進一塊暫存記憶體，等到 submit 之前一次上傳，再用一條指令緩衝把各段複製到原本的位置。
 * 保證：同一個 submit 之前的寫入順序不變；目的緩衝若在送出前被銷毀，就丟掉那一段（原本的寫入同樣沒有作用）。 */
export function batchWrites(device, on) {
  const q = device.queue, W0 = q.writeBuffer.bind(q), S0 = q.submit.bind(q), MAX = 65536, dead = new WeakSet(), own = new WeakSet();
  const st = { on: false, writes: 0, flushes: 0, copies: 0 };
  let cap = 1 << 20, mem = new ArrayBuffer(cap), u8 = new Uint8Array(mem), at = 0, ops = [], ring = [], ri = 0;
  const RING = 40;   // 同一塊暫存緩衝隔很久才會再用到；writeBuffer 本身有排序保證，輪替只是避免驅動等待
  const stage = () => { ri = (ri + 1) % RING; let b = ring[ri]; if (!b || b.size < cap) { if (b) b.destroy(); b = ring[ri] = device.createBuffer({ size: cap, usage: GPUBufferUsage.COPY_SRC | GPUBufferUsage.COPY_DST, label: 'batch-stage' }); own.add(b); } return b; };
  function flush() {
    if (!ops.length) return null; const L = ops, n = at; ops = []; at = 0; let e = null, b = null, last = null;
    // 相鄰的寫入（同一個緩衝、來源與目的都連續）併成一段
    const M = []; for (const o of L) { if (dead.has(o[0])) continue; if (last && last[0] === o[0] && last[1] + last[3] === o[1] && last[2] + last[3] === o[2]) { last[3] += o[3]; continue; } M.push(last = o); }
    if (!M.length) return null; b = stage(); W0(b, 0, mem, 0, n); e = device.createCommandEncoder({ label: 'batch-writes' }); for (const o of M) e.copyBufferToBuffer(b, o[2], o[0], o[1], o[3]); st.flushes++; st.copies += M.length; return e.finish();
  }
  q.writeBuffer = function (buf, off, data, dOff, size) {
    st.writes++; const view = ArrayBuffer.isView(data), bpe = view && data.BYTES_PER_ELEMENT || 1, s0 = (view ? data.byteOffset : 0) + (dOff || 0) * (view && !(data instanceof DataView) ? bpe : 1), len = size != null ? size * (view && !(data instanceof DataView) ? bpe : 1) : data.byteLength - (dOff || 0) * (view && !(data instanceof DataView) ? bpe : 1);
    if (!st.on || len > MAX || len === 0 || (len & 3) || (off & 3) || own.has(buf)) { const c = flush(); if (c) S0([c]); return W0(buf, off, data, dOff, size); }   // 大塊的直接寫；先送出排在前面的，維持順序
    if (at + len > cap) { const c = flush(); if (c) S0([c]); if (len > cap) return W0(buf, off, data, dOff, size); }
    u8.set(new Uint8Array(view ? data.buffer : data, s0, len), at); ops.push([buf, off, at, len]); at += len;
  };
  q.submit = function (cmds) { const c = flush(); return S0(c ? [c, ...cmds] : cmds); };
  const P = GPUBuffer.prototype; if (!P._bwDestroy) { P._bwDestroy = P.destroy; P.destroy = function () { dead.add(this); return this._bwDestroy(); }; }
  st.on = !!on; return st;
}

/* Three.js 只寫有變的欄位，一個物件常拆成 3～4 段。CPU 端的陣列本來就是完整的最新內容，從第一段頭寫到最後一段尾，結果相同、呼叫少很多 */
export function mergeRanges(backend) {
  const U = backend.bindingUtils, o = U.updateBinding.bind(U);
  U.updateBinding = (binding) => {
    const R = binding.updateRanges, n = R.length; if (n < 2) return o(binding); const a = binding.buffer, e = R[n - 1].start + R[n - 1].count, s = R[0].start; if (!(a instanceof Float32Array) || e - s > 1024) return o(binding);
    backend.device.queue.writeBuffer(backend.get(binding).buffer, s * 4, a, s, e - s);
  };
}

/* v3 build 68：資料沒變就不重傳
 * ① Three.js 對標成 DynamicDraw 的頂點資料，每一趟繪製（主畫面、座艙、每層陰影）都重傳一次，而且第一次之後會傳整塊。改成只看版本號：一幀只傳一次、只傳有寫的那一段
 * ② 實例化網格數量少時，位置矩陣放在「每個物件各一份」的參數區塊：一艘艦有幾個零件、畫幾趟就傳幾份。改走共用的頂點緩衝，整個艦種一份
 * ③ 手臂的骨架同理：改放貼圖，九個零件與陰影共用，一幀傳一次
 * 前提：改了資料一定要設 needsUpdate（本專案都有） */
export function freshOnly(renderer, NodeBuilder) {
  const A = renderer._attributes, o = A.update.bind(A), del = A.delete.bind(A), done = new WeakMap();   // 緩衝 → 已上傳的版本（交錯緩衝有好幾個屬性共用，要記在緩衝上）
  const st = { skipped: 0, sent: 0, all: false };   // all＝每次都整份重傳（測試用：和平常的畫面比對，抓漏傳）
  A.update = (at, type) => {
    const d = A.get(at), b = at.isInterleavedBufferAttribute ? at.data : at, was = done.get(b);
    if (st.all && d.version !== undefined) { b.clearUpdateRanges(); A.backend.updateAttribute(at); done.set(b, b.version); d.version = b.version; return; }
    if (d.version === undefined) { o(at, type); if (was !== undefined && was !== b.version) A.backend.updateAttribute(at); }   // 新的屬性、但緩衝早就建好：補傳落後的內容
    else if (was === b.version) { d.version = was; st.skipped++; return; }
    else if (was !== undefined && d.version >= b.version) A.backend.updateAttribute(at);
    else o(at, type);
    done.set(b, b.version); st.sent++;
  };
  A.delete = (at) => { done.delete(at.isInterleavedBufferAttribute ? at.data : at); return del(at); };
  const P = NodeBuilder.prototype, lim = P.getUniformBufferLimit;
  P.getUniformBufferLimit = function () { return this.object && (this.object.isInstancedMesh || this.object.isSkinnedMesh) ? 0 : lim.call(this); };
  return st;
}
