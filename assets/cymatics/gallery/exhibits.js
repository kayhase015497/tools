// 展品：兩座振動板、水盤、光之圓、音管、頻率畫廊、收藏牆
import * as THREE from 'three';
import { shared, SKY, glow, textPlane, HALL } from './world.js';
const { Phys, Tune, CATS, transpose } = window.CYM;
const N = 300;

export const PLATES = { square: { mat: 'steel', L: .24, h: .001 }, circle: { mat: 'brass', L: .24, h: .001 } };
const pp = k => { const p = PLATES[k]; return { nu: Phys.MAT[p.mat].nu, c: Phys.plateC(p.mat, p.h), L: p.L }; };
export function plateField(kind, f, drive) {
  const p = pp(kind), F = (kind === 'square' ? Phys.squareField : Phys.circleField)(Math.sqrt(2 * Math.PI * f / p.c) * p.L / 2, p.nu, drive, N);
  let a = 0, b = 0, s2 = 0, n = 0; for (let i = 0; i < F.R.length; i++) { const r = F.R[i], m = F.I[i]; if (r === r) { a += r * r - m * m; b += 2 * r * m; s2 += r * r + m * m; n++; } }
  const ph = Math.atan2(b, a) / 2, c = Math.cos(ph), s = Math.sin(ph), q = 1 / Math.sqrt(s2 / n), amp = new Float32Array(N * N), sig = new Float32Array(N * N);
  for (let i = 0; i < amp.length; i++) { const r = F.R[i], m = F.I[i]; if (r === r) { amp[i] = Math.hypot(r, m) * q; sig[i] = (r * c + m * s) * q; } } return { amp, sig };
}
const resCache = {};
export function resonances(kind, drive) {
  const key = kind + drive; if (resCache[key]) return resCache[key];
  const p = pp(kind), ms = (kind === 'square' ? Phys.squareModes(p.nu, drive) : Phys.circleModes(p.nu, drive !== 'c')).map(m => ({ f: Math.sqrt(m.mu) * p.c / (2 * Math.PI * (p.L / 2) ** 2), a: Math.abs(m.a) })).filter(m => m.f >= 7.83 && m.f <= 1e4);
  const top = Math.max(0, ...ms.map(m => m.a)), l = ms.filter(m => m.a > top * .02).map(m => m.f).sort((a, b) => a - b);
  return resCache[key] = l.filter((f, i) => !i || f / l[i - 1] > 1.0005);
}

class Plate {
  constructor(kind, scene, W, x, z, count) {
    this.kind = kind; this.drive = kind === 'square' ? 'c' : 'e'; this.R = 1.1; this.amp = new Float32Array(N * N); this.sig = new Float32Array(N * N); this.count = count;
    const g = this.group = new THREE.Group(); g.position.set(x, 1, z); scene.add(g);
    const geo = kind === 'square' ? new THREE.PlaneGeometry(2.2, 2.2, 120, 120).rotateX(-Math.PI / 2) : new THREE.RingGeometry(.001, 1.1, 144, 56).rotateX(-Math.PI / 2);
    this.h = new THREE.BufferAttribute(new Float32Array(geo.attributes.position.count * 3), 3); geo.setAttribute('aH', this.h); this.geo = geo;
    this.u = { uA: { value: 0 } };
    const mat = new THREE.MeshPhysicalMaterial({ color: kind === 'square' ? 0x1b2130 : 0x3b2414, metalness: .92, roughness: .34, clearcoat: .5, clearcoatRoughness: .18, side: THREE.DoubleSide });
    mat.onBeforeCompile = s => { s.uniforms.uA = this.u.uA; s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nattribute vec3 aH;uniform float uA;').replace('#include <beginnormal_vertex>', 'vec3 objectNormal=normalize(vec3(-aH.y*uA,1.,-aH.z*uA));').replace('#include <begin_vertex>', 'vec3 transformed=position+vec3(0.,aH.x*uA,0.);'); };
    const top = new THREE.Mesh(geo, mat); top.receiveShadow = true; g.add(top); this.mesh = top; top.userData.go = kind;
    // 台座與激振器
    const base = new THREE.Mesh(kind === 'square' ? new THREE.BoxGeometry(1.25, .62, 1.25) : new THREE.CylinderGeometry(.66, .66, .62, 72), W.M.trav); base.position.y = -.69; base.castShadow = base.receiveShadow = true; base.userData.go = kind; g.add(base);
    const slab = new THREE.Mesh(kind === 'square' ? new THREE.BoxGeometry(1.5, .035, 1.5) : new THREE.CylinderGeometry(.8, .8, .035, 72), W.M.black); slab.position.y = -.36; slab.castShadow = true; g.add(slab);
    this.rod = new THREE.Group(); const c1 = new THREE.Mesh(new THREE.CylinderGeometry(.018, .018, .34, 20), W.M.brass), c2 = new THREE.Mesh(new THREE.CylinderGeometry(.11, .13, .12, 40), W.M.brass); c1.position.y = -.18; c2.position.y = -.29; this.rod.add(c1, c2); g.add(this.rod);
    const u = new THREE.Mesh(kind === 'square' ? new THREE.BoxGeometry(1.27, .012, 1.27) : new THREE.CylinderGeometry(.67, .67, .012, 72), glow(0xffc98a, 3)); u.position.y = -.385; g.add(u);
    W.blocks.push([x - 1.15, x + 1.15, z - 1.15, z + 1.15]); W.solids.push(base);
    // 沙
    this.pos = new Float32Array(count * 3); this.sh = new Float32Array(count); for (let i = 0; i < count; i++) this.drop(i);
    const sg = this.sg = new THREE.BufferGeometry(); this.pa = new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage); this.ha = new THREE.BufferAttribute(this.sh, 1).setUsage(THREE.DynamicDrawUsage); sg.setAttribute('position', this.pa); sg.setAttribute('aS', this.ha);
    this.su = { uA: this.u.uA, uPx: { value: 800 }, uNight: shared.uNight };
    this.sand = new THREE.Points(sg, new THREE.ShaderMaterial({ uniforms: this.su,
      vertexShader: 'attribute float aS;uniform float uA,uPx;varying float vR;void main(){vR=fract(sin(float(gl_VertexID)*12.9898)*43758.5453);vec3 p=position;p.y+=aS*uA+.005;vec4 m=modelViewMatrix*vec4(p,1.);gl_Position=projectionMatrix*m;gl_PointSize=max(1.,(.0085+.005*vR)*uPx/-m.z);}',
      fragmentShader: 'varying float vR;uniform float uNight;void main(){vec2 q=gl_PointCoord*2.-1.;float r=dot(q,q);if(r>1.)discard;vec3 n=vec3(q.x,-q.y,sqrt(1.-r));float l=.3+.85*max(dot(n,normalize(vec3(-.25,.85,.45))),0.);vec3 c=mix(vec3(.86,.6,.3),vec3(1.,.87,.64),vR);gl_FragColor=vec4(c*l*.72+pow(max(n.y,0.),24.)*.12,1.);}' })); this.sand.frustumCulled = false; g.add(this.sand);
    this.setDrive(this.drive);
  }
  drop(i) { let x, z; do { x = Math.random() * 2 - 1; z = Math.random() * 2 - 1; } while (this.kind === 'circle' && x * x + z * z > .985); this.pos[i * 3] = x * this.R; this.pos[i * 3 + 1] = 0; this.pos[i * 3 + 2] = z * this.R; }
  scatter() { for (let i = 0; i < this.count; i++) this.drop(i); }
  setDrive(d) { this.drive = d; const r = this.kind === 'circle' ? 1.04 : 1.03; this.rod.position.set(d === 'c' ? 0 : r, -.012, d === 'k' ? r : 0); }
  setF(f) {
    const F = plateField(this.kind, f, this.drive); this.amp = F.amp; this.sig = F.sig;
    const p = this.geo.attributes.position, a = this.h.array, s = this.sig, h = 2 * this.R / N, at = (u, v) => { u = Math.min(N - 1.001, Math.max(0, u)); v = Math.min(N - 1.001, Math.max(0, v)); const x = u | 0, y = v | 0, i = u - x, j = v - y, k = y * N + x; return s[k] * (1 - i) * (1 - j) + s[k + 1] * i * (1 - j) + s[k + N] * (1 - i) * j + s[k + N + 1] * i * j; };
    for (let i = 0; i < p.count; i++) { const u = (p.getX(i) / this.R + 1) / 2 * N - .5, v = (p.getZ(i) / this.R + 1) / 2 * N - .5; a[i * 3] = at(u, v); a[i * 3 + 1] = (at(u + 1, v) - at(u - 1, v)) / (2 * h); a[i * 3 + 2] = (at(u, v + 1) - at(u, v - 1)) / (2 * h); } this.h.needsUpdate = true;
    const R = resonances(this.kind, this.drive); let near = R[0] || f; for (const r of R) if (Math.abs(r - f) < Math.abs(near - f)) near = r; this.near = near; this.off = f / near - 1; this.first = R[0]; this.power = 1 / Math.sqrt(1 + (this.off / .012) ** 2); this.f = f;
  }
  update(t, dt, active) {
    const k = Math.sqrt(Math.max(.2, 400 / Math.max(120, this.f))); this.u.uA.value = Math.sin(t * 15) * (.0035 + .008 * this.power) * k;
    if (!active) return;
    const step = Math.min(2.2, dt * 60), P = this.pos, H = this.sh, R = this.R, A = this.amp, S = this.sig, circ = this.kind === 'circle';
    for (let i = 0; i < this.count; i++) { const j = i * 3; let c = Math.min(N - 1, (P[j + 2] / R + 1) / 2 * N | 0) * N + Math.min(N - 1, (P[j] / R + 1) / 2 * N | 0); const a = A[c];
      if (a > .035) { const d = Math.min(a, 1.6) * .03 * step, x = P[j] + (Math.random() - .5) * d, z = P[j + 2] + (Math.random() - .5) * d; if (circ ? x * x + z * z > R * R * .985 : Math.abs(x) >= R || Math.abs(z) >= R) this.drop(i); else { P[j] = x; P[j + 2] = z; } P[j + 1] = Math.random() * Math.min(a, 1.8) * .012; c = Math.min(N - 1, (P[j + 2] / R + 1) / 2 * N | 0) * N + Math.min(N - 1, (P[j] / R + 1) / 2 * N | 0); } else P[j + 1] = 0; H[i] = S[c]; }
    this.pa.needsUpdate = this.ha.needsUpdate = true;
  }
}

// 自動換水盤尺寸，讓波紋保持在看得清楚的範圍
function dishFor(f, max) { const k = Phys.waterK(f); for (const d of [10, 5, 2]) if (k * d / 200 <= max) return { d, X: k * d / 200, lam: 2 * Math.PI / k * 1000 }; return { d: 2, X: k * .01, lam: 2 * Math.PI / k * 1000 }; }

class Basin {
  constructor(scene, W, z) {
    this.sym = null; const g = this.group = new THREE.Group(); g.position.set(0, 0, z); scene.add(g);
    const ring = new THREE.Mesh(new THREE.LatheGeometry([[1.38, .02], [1.62, .02], [1.78, .2], [1.8, .56], [1.74, .62], [1.53, .62], [1.5, .58], [1.5, .3], [0, .3]].map(p => new THREE.Vector2(...p)), 120), W.M.black); ring.castShadow = ring.receiveShadow = true; ring.userData.go = 'dish'; g.add(ring); W.solids.push(ring); W.blocks.push([-1.8, 1.8, z - 1.8, z + 1.8]);
    const lip = new THREE.Mesh(new THREE.TorusGeometry(1.52, .012, 12, 160).rotateX(Math.PI / 2), W.M.brass); lip.position.y = .622; g.add(lip);
    for (const r of [1.6, 1.05, .5]) { const l = new THREE.Mesh(new THREE.TorusGeometry(r, .022, 12, 140).rotateX(Math.PI / 2), glow(0xe8f3ff, 4.5)); l.position.y = 3.5; g.add(l); }
    for (const [x, zz] of [[1.05, 0], [-1.05, 0], [0, 1.05], [0, -1.05], [.5, 0], [-.5, 0]]) { const c = new THREE.Mesh(new THREE.CylinderGeometry(.003, .003, 1.7, 5), W.M.black); c.position.set(x, 4.35, zz); g.add(c); }
    this.data = new Uint16Array(2049 * 4); this.tex = new THREE.DataTexture(this.data, 2049, 1, THREE.RGBAFormat, THREE.HalfFloatType); this.tex.magFilter = this.tex.minFilter = THREE.LinearFilter;
    this.u = { ...shared, uT: { value: this.tex }, uM: { value: 0 }, uX: { value: 10 }, uS: { value: 0 }, uC: { value: new THREE.Vector3(0, .57, z) } };
    const w = new THREE.Mesh(new THREE.CircleGeometry(1.5, 128).rotateX(-Math.PI / 2), new THREE.ShaderMaterial({ uniforms: this.u, vertexShader: 'varying vec3 vW;void main(){vec4 w=modelMatrix*vec4(position,1.);vW=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;}',
      fragmentShader: `varying vec3 vW;uniform sampler2D uT;uniform float uM,uX,uS;uniform vec3 uC;${SKY}
      float ring(vec3 p,float r,float w){return smoothstep(w,w*.35,abs(length(p.xz-uC.xz)-r));}
      void main(){vec2 p=(vW.xz-uC.xz)/1.5;float r=min(length(p),1.);vec4 T=texture2D(uT,vec2((r*2048.+.5)/2049.,.5));float a=atan(p.x,-p.y),c=cos(uM*a),s=sin(uM*a);
      vec2 er=p/max(r,1e-4),et=vec2(-er.y,er.x);vec2 g=er*T.g*c-et*uM*T.r*s/max(r*uX,.02);
      float px=uX*length(fwidth(p));g*=uS*smoothstep(2.6,1.,px);
      vec3 n=normalize(vec3(-g.x,1.,-g.y)),V=normalize(vW-cameraPosition),R=reflect(V,n);R.y=max(R.y,.02);
      vec3 q=vW+R*((3.5-vW.y)/R.y);vec3 l=vec3(.85,.94,1.)*(ring(q,1.6,.15)+ring(q,1.05,.15)+ring(q,.5,.13))*2.6;
      vec3 win=vW+R*((-9.-vW.z)/min(R.z,-.001));float inw=R.z<0.?smoothstep(5.2,5.,win.y)*smoothstep(11.2,10.8,abs(win.x)):0.;
      vec3 room=mix(vec3(.045,.036,.03),vec3(.16,.1,.06),smoothstep(.2,0.,abs(R.y-.5)));
      vec3 env=mix(room,skyBase(R),inw)+l;float F=.1+.9*pow(1.-max(dot(-V,n),0.),4.);
      vec3 body=mix(vec3(.006,.045,.06),vec3(.02,.13,.15),clamp(.5+T.r*c*uS*1.2,0.,1.));gl_FragColor=vec4(mix(body,env,F),1.);}` })); w.position.y = .57; w.userData.go = 'dish'; g.add(w); this.mesh = w;
  }
  setF(f) {
    const D = dishFor(f, 125), m = Phys.dishMode(D.X, this.sym); this.info = { ...D, m }; if (!m) { this.flat = true; return; } this.flat = false;
    const K = 2048, T = new Float32Array(K + 1), G = new Float32Array(K + 1); let a = 0, b = 0; for (let i = 0; i <= K; i++) { const J = Phys.besselJ(m.m + 1, m.x * i / K); T[i] = J[m.m]; G[i] = m.m ? (J[m.m - 1] - J[m.m + 1]) / 2 : -J[1]; a += T[i] ** 2 * i / K; b += G[i] ** 2 * i / K; }
    const q = 1 / Math.sqrt(b / K * 2 || 1); for (let i = 0; i <= K; i++) { this.data[i * 4] = THREE.DataUtils.toHalfFloat(T[i] * q); this.data[i * 4 + 1] = THREE.DataUtils.toHalfFloat(G[i] * q); } this.tex.needsUpdate = true; this.u.uM.value = m.m; this.u.uX.value = m.x;
  }
  update(t) { this.u.uS.value = this.flat ? 0 : .27 * Math.cos(t * 1.5); }
}

// 對稱波紋（畫作與光之圓共用）
const ART = { vertexShader: 'varying vec2 vU;void main(){vU=uv*2.-1.;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `varying vec2 vU;uniform float uN,uX,uPh,uK,uRound;uniform vec3 cA,cB,cC;
  void main(){float rr=length(vU);if(uRound>.5&&rr>1.)discard;float s=0.;for(int j=0;j<8;j++){if(float(j)>=uN)break;float a=float(j)*3.14159265/uN;s+=cos(dot(vU,vec2(cos(a),sin(a)))*uX);}s*=sqrt(2./uN);
  float px=uX*length(fwidth(vU)),fd=smoothstep(3.,1.2,px),v=s*uPh;float w=max(fwidth(v),.012);
  float line=1.-smoothstep(w*.6,w*1.7+.03,abs(v));vec3 c=mix(cA,cB,smoothstep(-1.6,1.9,v));c=mix(c,cC,smoothstep(1.1,2.6,v));c+=cC*line*.22;c=mix(mix(cA,cB,.45),c,fd);
  c*=mix(1.,1.-.35*rr*rr,1.);gl_FragColor=vec4(c*uK,1.);}` };
const col = h => ({ value: new THREE.Color(h) });
const artMat = (n, X, p, k, round) => new THREE.ShaderMaterial({ ...ART, uniforms: { uN: { value: n }, uX: { value: X }, uPh: { value: 1 }, uK: { value: k }, uRound: { value: round ? 1 : 0 }, cA: col(p[0]), cB: col(p[1]), cC: col(p[2]) } });
export const PAL = { pitch: [3, ['#16181f', '#8a6a3c', '#f3dfae']], earth: [2, ['#1d0d0a', '#a63a1c', '#ffc46b']], air: [4, ['#081424', '#2f6f94', '#d9f3f5']], sun: [5, ['#2a0f05', '#d9781d', '#fff0b8']], astro: [6, ['#0a0a1e', '#4c3f92', '#e9d2ff']], orbit: [6, ['#0b1512', '#3c7763', '#eadfb4']] };

class Disc {
  constructor(scene, W) {
    this.n = 4; const g = new THREE.Group(); g.position.set(-HALL.x + .12, 2.55, -5); g.rotation.y = Math.PI / 2; scene.add(g);
    this.mat = artMat(4, 40, ['#07081a', '#7a4a1e', '#ffd99a'], 1.5, true); const d = new THREE.Mesh(new THREE.CircleGeometry(1.75, 128), this.mat); d.position.z = .06; d.userData.go = 'fold'; g.add(d); this.mesh = d;
    const rim = new THREE.Mesh(new THREE.TorusGeometry(1.79, .045, 20, 160), W.M.brass); rim.position.z = .05; g.add(rim); const halo = new THREE.Mesh(new THREE.TorusGeometry(1.9, .02, 8, 160), glow(0xffbd78, 4)); halo.position.z = -.05; g.add(halo);
    const l = new THREE.PointLight(0xffb878, 14, 7, 1.7); l.position.set(-HALL.x + 1.2, 2.5, -5); scene.add(l);
  }
  setF(f) { this.info = dishFor(f, 75); this.mat.uniforms.uN.value = this.n; this.mat.uniforms.uX.value = this.info.X; }
  update(t) { this.mat.uniforms.uPh.value = Math.cos(t * .9); }
}

class Chimes {
  constructor(scene, W) {
    this.tubes = []; const x = HALL.x - .75; const beam = new THREE.Mesh(new THREE.BoxGeometry(.09, .09, 6.4), W.M.black); beam.position.set(x, 4.35, -4.9); beam.castShadow = true; scene.add(beam);
    for (const z of [-7.9, -1.9]) { const c = new THREE.Mesh(new THREE.CylinderGeometry(.008, .008, .85, 8), W.M.black); c.position.set(x, 4.78, z); scene.add(c); }
    const geo = new THREE.CylinderGeometry(.045, .045, 1, 32, 1, true).translate(0, -.5, 0);
    for (let i = 0; i < 12; i++) { const p = new THREE.Group(); p.position.set(x, 4.3, -7.65 + i * .5); scene.add(p);
      const w = new THREE.Mesh(new THREE.CylinderGeometry(.0025, .0025, .3, 4), W.M.black); w.position.y = -.15; const m = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ color: [1, 3, 6, 8, 10].includes(i) ? 0x6b4a34 : 0xd2a55f, metalness: 1, roughness: .17, emissive: 0xff9a40, emissiveIntensity: 0, side: THREE.DoubleSide })); m.position.y = -.3; m.castShadow = true;
      const hit = new THREE.Mesh(new THREE.BoxGeometry(.3, 3.2, .46), new THREE.MeshBasicMaterial({ visible: false })); hit.position.y = -1.7; hit.userData.chime = i; p.add(w, m, hit);
      const lab = textPlane([[Tune.NAMES[i], .62, 700, '#ecd9b4', "'Space Mono'"]], .34, .26, { align: 'center' }); lab.position.set(HALL.x - .08, .95, -7.65 + i * .5); lab.rotation.y = -Math.PI / 2; scene.add(lab); this.tubes.push({ p, m, hit, v: 0, a: 0, g: 0 }); }
  }
  tune(fs) { const lo = Math.min(...fs); fs.forEach((f, i) => { this.tubes[i].m.scale.y = 2.75 * Math.sqrt(lo / f); }); } // 管長與頻率平方根成反比
  strike(i) { this.tubes[i].v = 1.1; this.tubes[i].g = 1; }
  update(dt) { for (const t of this.tubes) { t.v += (-14 * t.a - .8 * t.v) * dt; t.a += t.v * dt; t.p.rotation.z = t.a * .3; t.g *= Math.exp(-dt * 1.1); t.m.material.emissiveIntensity = t.g * .55; } }
}

function frame(scene, W, w, art, x, y, z, ry, data) {
  const g = new THREE.Group(); g.position.set(x, y, z); g.rotation.y = ry; scene.add(g);
  const b = new THREE.Mesh(new THREE.BoxGeometry(w + .16, w + .16, .05), W.M.black), mt = new THREE.Mesh(new THREE.PlaneGeometry(w + .12, w + .12), W.M.white), a = new THREE.Mesh(new THREE.PlaneGeometry(w, w), art); b.position.z = .025; mt.position.z = .052; a.position.z = .055; b.castShadow = true; g.add(b, mt, a); for (const m of [b, mt, a]) Object.assign(m.userData, data); return { g, b, mt, a };
}

class Gallery {
  constructor(scene, W) {
    this.items = []; const sets = [['pitch', 'N', -4.35], ['earth', 'N', 3.95], ['air', 'S', 3.0, 1], ['sun', 'S', -4.6, 1], ['orbit', 'B', 5.2, 1], ['astro', 'B', -5.2, 1]];
    for (const [c, wall, cx] of sets) { const L = CATS[c][2], sp = 1.28, [n, pal] = PAL[c], dir = wall === 'S' ? 1 : wall === 'B' ? -1 : -1, z = wall === 'N' ? 6.845 : wall === 'S' ? 7.155 : 12.995, ry = wall === 'S' ? 0 : Math.PI;
      const t = textPlane([[CATS[c][0], .8, 700]], 2.4, .3, { align: 'center' }); t.position.set(cx, 2.85, z + dir * .012); t.rotation.y = ry; scene.add(t);
      L.forEach(([name, f, desc], i) => { const x = cx + (i - (L.length - 1) / 2) * sp * dir, [g, o] = transpose(f), D = dishFor(g, 42), mat = artMat(n, D.X, pal, .85, false), F = frame(scene, W, .86, mat, x, 1.78, z, ry, { preset: c + i });
        const lab = textPlane([[name, .3, 700], [(o ? g.toFixed(2) : f) + ' Hz', .27, 400, '#e3bd7c', "'Space Mono'"]], .95, .2, { align: 'center' }); lab.position.set(x, 1.13, z + dir * .012); lab.rotation.y = ry; scene.add(lab);
        this.items.push({ id: c + i, c, name, real: f, f: g, o, desc, mat, F, x, z, dir }); }); }
  }
}

class Trophy {
  constructor(scene, W) {
    this.slots = []; const blank = () => new THREE.MeshStandardMaterial({ color: 0x15171d, roughness: .8 });
    const t = textPlane([['共振收藏', .8, 700]], 2.4, .3, { align: 'center' }); t.position.set(-HALL.x + .02, 3.55, 10); t.rotation.y = Math.PI / 2; scene.add(t);
    for (let r = 0; r < 3; r++) for (let c = 0; c < 4; c++) this.slots.push(frame(scene, W, .66, blank(), -HALL.x + .004, 2.95 - r * .92, 11.38 - c * .92, Math.PI / 2, { go: 'trophy' }));
    const s = textPlane([['Cymatics', .17, 700, '#ecd9b4', "'Space Mono'"], ['聲音會在物體上留下形狀。沙粒從劇烈震動處被彈開，聚到靜止的節線；水面則隨振動長出駐波。', .068], ['每件展品都由真實振動方程式即時計算。同一個頻率換一塊板子，圖案就完全不同。', .068]], 3.4, 2, {}); s.position.set(HALL.x - .02, 2, 10); s.rotation.y = -Math.PI / 2; scene.add(s);
  }
  show(list) { list.slice(-12).reverse().forEach((c, i) => { const S = 160, F = plateField(c.k, c.f, c.d), d = new Uint8Array(S * S * 4); for (let y = 0, q = 0; y < S; y++) for (let x = 0; x < S; x++, q++) { const X = x * N / S | 0, Y = y * N / S | 0, i = Y * N + X, a = F.amp[i], out = c.k === 'circle' && Math.hypot(x - S / 2, y - S / 2) > S / 2 - 1, v = out ? 0 : Math.exp(-((a / .13) ** 2)) * (.75 + Math.random() * .25); const b = c.k === 'circle' ? [44, 27, 16] : [20, 26, 40]; for (let j = 0; j < 3; j++) d[q * 4 + j] = (out ? 9 : b[j]) + v * ([232, 196, 130][j] - b[j]); d[q * 4 + 3] = 255; }
      const t = new THREE.DataTexture(d, S, S); t.colorSpace = THREE.SRGBColorSpace; t.magFilter = THREE.LinearFilter; t.needsUpdate = true; const s = this.slots[i], o = s.a.material; s.a.material = new THREE.MeshStandardMaterial({ map: t, roughness: .7, emissive: 0xffffff, emissiveMap: t, emissiveIntensity: .35 }); o.map?.dispose(); o.dispose(); }); }
}
export function buildExhibits(scene, W, sand) {
  return { square: new Plate('square', scene, W, -5.5, -1, sand), circle: new Plate('circle', scene, W, 5.5, -1, sand), dish: new Basin(scene, W, -4.9), fold: new Disc(scene, W), chimes: new Chimes(scene, W), gallery: new Gallery(scene, W), trophy: new Trophy(scene, W) };
}
