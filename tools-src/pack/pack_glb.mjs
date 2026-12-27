/* 模型打包（B29）：量化＋meshopt 壓縮＋貼圖轉 WebP。
 *   npm i @gltf-transform/core @gltf-transform/extensions @gltf-transform/functions meshoptimizer sharp
 *   node pack_glb.mjs <輸出資料夾> <檔案.glb>…       加 --raw 的檔案（有骨架）只做無損壓縮
 * 原始檔保留在 models/（網頁 v2 與之後的修改都用它），網頁 v3 讀 models/pack/。 */
import { NodeIO } from '@gltf-transform/core'; import { ALL_EXTENSIONS, EXTMeshoptCompression } from '@gltf-transform/extensions'; import { reorder, quantize, textureCompress, prune, dedup } from '@gltf-transform/functions'; import { MeshoptEncoder, MeshoptDecoder } from 'meshoptimizer'; import sharp from 'sharp'; import fs from 'node:fs'; import path from 'node:path';
await MeshoptEncoder.ready; await MeshoptDecoder.ready; const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.encoder': MeshoptEncoder, 'meshopt.decoder': MeshoptDecoder }); const [out, ...files] = process.argv.slice(2); let raw = false, a = 0, b = 0; fs.mkdirSync(out, { recursive: true });
for (const f of files) {
  if (f === '--raw') { raw = true; continue; } const d = await io.read(f); await d.transform(dedup({ keepUniqueNames: true }), prune({ keepLeaves: true, keepAttributes: true, keepExtras: true })); if (d.getRoot().listTextures().length) await d.transform(textureCompress({ encoder: sharp, targetFormat: 'webp', quality: 86, effort: 90, slots: /^(?!normal)/ }), textureCompress({ encoder: sharp, targetFormat: 'webp', quality: 93, effort: 90, slots: /^normal/ }));
  if (!raw) for (const m of d.getRoot().listMeshes()) for (const p of m.listPrimitives()) { const u = p.getAttribute('TEXCOORD_0'); if (u && /^ax_/.test(p.getMaterial()?.getName() || '') && !u.getExtras().s) { const a = Float32Array.from(u.getArray(), (v) => v / 32); u.setArray(a); u.setExtras({ s: 1 }); } }   // 聯軍共用貼圖的 UV 重複很多次：縮到 0～1 才能量化，載入後由 sw-ax.js 乘回 32
  if (!raw) await d.transform(reorder({ encoder: MeshoptEncoder, target: 'size' }), quantize({ quantizePosition: 16, quantizeNormal: 10, quantizeTexcoord: 16, quantizeColor: 8, quantizationVolume: 'mesh' })); d.createExtension(EXTMeshoptCompression).setRequired(true).setEncoderOptions({ method: raw ? EXTMeshoptCompression.EncoderMethod.QUANTIZE : EXTMeshoptCompression.EncoderMethod.FILTER });
  const o = path.join(out, path.basename(f)); await io.write(o, d); const x = fs.statSync(f).size, y = fs.statSync(o).size; a += x; b += y; console.log(path.basename(f).padEnd(24), (x / 1e6).toFixed(2), '→', (y / 1e6).toFixed(2), 'MB'); raw = false;
}
console.log('合計', (a / 1e6).toFixed(1), '→', (b / 1e6).toFixed(1), 'MB');
