// 建築、光線、天空與海。單位為公尺；-z 為海的方向
import * as THREE from 'three';
import { Reflector } from 'three/addons/objects/Reflector.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';

export const HALL = { x: 11, zN: -9, zS: 13, h: 5.2, part: 7 };
export const shared = { uTime: { value: 0 }, uNight: { value: 0 }, uSun: { value: new THREE.Vector3(-.38, .13, -1).normalize() } };

export const NOISE = /* glsl */`
float h21(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float a=.5,s=0.;for(int i=0;i<5;i++){s+=a*vn(p);p=p*2.03+17.1;a*=.5;}return s;}`;
export const SKY = /* glsl */`
uniform float uTime,uNight;uniform vec3 uSun;${NOISE}
vec3 skyBase(vec3 d){
  float h=max(d.y,0.),s=max(dot(normalize(vec3(d.x,d.y*.6,d.z)),uSun),0.);
  vec3 dusk=mix(vec3(.95,.45,.25),vec3(.42,.27,.4),smoothstep(0.,.2,h));dusk=mix(dusk,vec3(.12,.15,.3),smoothstep(.12,.5,h));dusk=mix(dusk,vec3(.025,.045,.12),smoothstep(.4,1.,h));
  dusk+=vec3(1.3,.55,.16)*pow(s,18.)*.6+vec3(1.2,.7,.35)*pow(s,160.);
  vec3 ni=mix(vec3(.035,.06,.115),vec3(.006,.011,.03),smoothstep(0.,.6,h));ni+=vec3(.12,.16,.24)*pow(s,30.)*.5;
  return mix(dusk,ni,uNight);}
vec3 skyFull(vec3 d){
  vec3 c=skyBase(d);float s=dot(d,uSun);
  if(d.y>0.){
    vec2 q=d.xz/(d.y+.12);float cl=smoothstep(.48,.85,fbm(q*vec2(.55,1.5)+vec2(uTime*.004,0.)))*smoothstep(.02,.16,d.y);
    vec3 lit=mix(vec3(1.25,.5,.27),vec3(.05,.065,.1),uNight);c=mix(c,mix(lit,vec3(.24,.15,.24)*(1.-uNight*.8),smoothstep(.1,.6,d.y)),cl*.65);
    vec2 g=d.xz/(1.+d.y)*170.,id=floor(g);float r=h21(id);vec2 o=fract(g)-.5;
    c+=vec3(.9,.95,1.1)*step(.975,r)*smoothstep(.22,.0,length(o))*(.35+.65*h21(id+3.))*mix(smoothstep(.45,.9,d.y)*.5,smoothstep(.05,.3,d.y),uNight)*(1.-cl);
  }
  c+=mix(vec3(9.,5.,2.4)*smoothstep(.99935,.9996,s),vec3(2.6,2.8,3.1)*smoothstep(.99965,.9998,s),uNight);
  float a=atan(d.x,-d.z);
  float m2=.035+.055*fbm(vec2(a*3.+9.,1.)),m1=.004+.05*fbm(vec2(a*4.6,4.))*smoothstep(.12,.6,abs(a+.25));
  c=mix(c,mix(vec3(.36,.2,.24),vec3(.018,.026,.05),uNight),smoothstep(.002,-.002,d.y-m2)*.75);
  c=mix(c,mix(vec3(.1,.07,.11),vec3(.007,.01,.02),uNight),smoothstep(.0015,-.0015,d.y-m1));
  return c;}`;

// ---------- 程序材質 ----------
function rng(seed) { return () => (seed = (seed * 16807) % 2147483647) / 2147483647; }
function noiseField(S, per, oct, seed, sx = 1, sy = 1) { // 可無縫拼接的 fbm
  const out = new Float32Array(S * S); let a = .5, tot = 0;
  for (let o = 0; o < oct; o++) {
    const px = per * sx << o, py = per * sy << o, r = rng(seed + o * 97 + 1), g = new Float32Array(px * py); for (let i = 0; i < g.length; i++) g[i] = r();
    for (let y = 0, i = 0; y < S; y++) { const v = y / S * py, y0 = v | 0, y1 = (y0 + 1) % py; let fy = v - y0; fy = fy * fy * (3 - 2 * fy);
      for (let x = 0; x < S; x++, i++) { const u = x / S * px, x0 = u | 0, x1 = (x0 + 1) % px; let fx = u - x0; fx = fx * fx * (3 - 2 * fx);
        const t = g[y0 * px + x0] * (1 - fx) + g[y0 * px + x1] * fx, b = g[y1 * px + x0] * (1 - fx) + g[y1 * px + x1] * fx; out[i] += a * (t * (1 - fy) + b * fy); } }
    tot += a; a *= .5;
  }
  for (let i = 0; i < out.length; i++) out[i] /= tot; return out;
}
function makeTex(S, fn, srgb = true) {
  const d = new Uint8Array(S * S * 4); for (let i = 0; i < S * S; i++) { const c = fn(i % S, i / S | 0, i); d[i * 4] = c[0]; d[i * 4 + 1] = c[1]; d[i * 4 + 2] = c[2]; d[i * 4 + 3] = 255; }
  const t = new THREE.DataTexture(d, S, S); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true; t.anisotropy = 8;
  if (srgb) t.colorSpace = THREE.SRGBColorSpace; t.needsUpdate = true; return t;
}
const mix3 = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];

// 依房間平面做解析式環境遮蔽，讓牆角自然變暗
function arch(m) {
  m.onBeforeCompile = s => {
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vWp;varying vec3 vWn;')
      .replace('#include <project_vertex>', '#include <project_vertex>\nvec4 wpA=vec4(transformed,1.);vec3 wnA=objectNormal;\n#ifdef USE_INSTANCING\nwpA=instanceMatrix*wpA;\n#endif\nvWp=(modelMatrix*wpA).xyz;vWn=normalize(mat3(modelMatrix)*wnA);');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vWp;varying vec3 vWn;float aoD(float d){return 1.-.5*exp(-abs(d)*2.4);}')
      .replace('#include <aomap_fragment>', `#include <aomap_fragment>
        {vec3 n=abs(vWn);float a=1.;
        if(vWp.z>-9.3){a*=mix(aoD(vWp.y),1.,n.y)*mix(aoD(vWp.y-5.2),1.,n.y)*mix(aoD(11.-abs(vWp.x)),1.,n.x)*mix(aoD(vWp.z-13.),1.,n.z);
        if(abs(vWp.x)<7.6)a*=mix(aoD(vWp.z-7.),1.,n.z);}
        reflectedLight.indirectDiffuse*=a;reflectedLight.indirectSpecular*=a;reflectedLight.directDiffuse*=mix(1.,a,.45);}`);
  };
  return m;
}
export const glow = (c, k) => new THREE.MeshBasicMaterial({ color: new THREE.Color(c).multiplyScalar(k) });

export function textPlane(lines, w, h, { align = 'left', color = '#e9e3d6' } = {}) { // lines: [文字, 字級(相對高度), 字重, 顏色]
  const H = Math.min(512, Math.round(h * 420)), W = Math.round(H * w / h), c = document.createElement('canvas'); c.width = W; c.height = H; const g = c.getContext('2d');
  const tex = new THREE.CanvasTexture(c); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 8;
  const draw = () => { g.clearRect(0, 0, W, H); g.textAlign = align; g.textBaseline = 'top'; let y = H * .04;
    for (const [t, s, wt = 400, col = color, font = "'Noto Sans TC'"] of lines) { const px = s * H; g.font = `${wt} ${px}px ${font},sans-serif`; g.fillStyle = col;
      let row = ''; const x = align === 'center' ? W / 2 : 2, put = () => { g.fillText(row, x, y); y += px * 1.45; row = ''; };
      for (const ch of t) { if (g.measureText(row + ch).width > W - 4) put(); row += ch; } if (row) put(); }
    tex.needsUpdate = true; };
  draw(); document.fonts?.ready.then(draw);
  const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map: tex, transparent: true, depthWrite: false })); m.userData.redraw = l => { lines = l; draw(); }; return m;
}

export function buildWorld(scene, renderer) {
  const solids = [], blocks = [], S = 512;
  const n1 = noiseField(S, 4, 7, 11), n2 = noiseField(S, 32, 4, 23), n3 = noiseField(S, 3, 5, 41, 1, 14), n4 = noiseField(S, 2, 7, 57, 1, 3);
  const line = (a, p, w) => { const d = Math.abs(((a % p) + p) % p - p / 2); return d > p / 2 - w ? 1 : 0; };
  const hole = (x, y) => { const u = ((x % 256) + 256) % 256, v = ((y % 256) + 256) % 256; const r = Math.min(Math.hypot(u - 48, v - 48), Math.hypot(u - 208, v - 48), Math.hypot(u - 48, v - 208), Math.hypot(u - 208, v - 208)); return r < 4.5 ? .45 : r < 6 ? .85 : 1; };
  const conc = (x, y, i) => (.76 + .3 * (n1[i] - .5) + .16 * (n2[i] - .5)) * (line(x, 256, 1) || line(y, 256, 1) ? .7 : 1) * hole(x, y);
  const T = {
    conc: makeTex(S, (x, y, i) => { const v = conc(x, y, i) * 205; return [v, v * .99, v * .985]; }),
    concB: makeTex(S, (x, y, i) => { const v = Math.min(255, conc(x, y, i) * 300); return [v, v, v]; }, false),
    floor: makeTex(S, (x, y, i) => { const j = line(x, 512, 1) || line(y, 512, 1) ? .55 : 1, v = Math.abs(n4[i] - .5) * 2, k = Math.exp(-v * 26) * .22; return mix3([84, 85, 88], [160, 158, 154], k + (n1[i] - .3) * .55).map(c => c * j); }),
    wood: makeTex(S, (x, y, i) => { const pl = x / 128 | 0, sh = [0, .16, -.1, .08][pl], g = n3[(i + pl * 137 * S) % (S * S)], ring = .5 + .5 * Math.sin((n4[(y * S + x) % (S * S)] * 26 + x * .07 + pl * 9)); const c = mix3([52, 35, 25], [118, 82, 56], Math.min(1, Math.max(0, g * .75 + ring * .25 + sh))); const e = line(x, 128, 1) ? .4 : 1; return c.map(v => v * e); }),
    trav: makeTex(S, (x, y, i) => { const p = n3[i] > .69 && n2[i] > .5 ? .68 : 1; const c = mix3([172, 162, 148], [216, 208, 194], n3[i] * .6 + n1[i] * .4); return c.map(v => v * p); }),
    cloth: makeTex(S, (x, y, i) => { const v = 175 + 45 * (n2[i] - .5) + 22 * ((x >> 1) + (y >> 1) & 1); return [v, v * .97, v * .92]; }),
  };
  const std = (o, a = true) => { const m = new THREE.MeshStandardMaterial(o); return a ? arch(m) : m; };
  const M = {
    conc: std({ map: T.conc, bumpMap: T.concB, bumpScale: 1.6, roughness: .86 }), floor: std({ map: T.floor, roughness: .42 }), wood: std({ map: T.wood, roughness: .52 }), trav: std({ map: T.trav, bumpMap: T.trav, bumpScale: 1, roughness: .6 }),
    black: std({ color: 0x14151a, roughness: .42, metalness: .7 }), brass: std({ color: 0xc89a55, roughness: .24, metalness: 1 }), sofa: std({ map: T.cloth, color: 0xb9ad9c, roughness: .95 }), rug: std({ map: T.cloth, color: 0x5b5f6b, roughness: 1 }), leather: std({ color: 0x5a3220, roughness: .5 }),
    ink: std({ map: T.cloth, color: 0x4a4b55, roughness: .95 }),
    white: std({ color: 0xcfc8bc, roughness: .9 }),
  };
  // 依公尺鋪貼圖的方塊
  function box(w, h, d, mat, x, y, z, { solid = true, shadow = true, uv = 2, block = false } = {}) {
    const g = new THREE.BoxGeometry(w, h, d), p = g.attributes.position, n = g.attributes.normal, t = g.attributes.uv;
    for (let i = 0; i < p.count; i++) { const X = p.getX(i) + x, Y = p.getY(i) + y, Z = p.getZ(i) + z; if (Math.abs(n.getY(i)) > .5) t.setXY(i, X / uv, Z / uv); else if (Math.abs(n.getX(i)) > .5) t.setXY(i, Z / uv, Y / uv); else t.setXY(i, X / uv, Y / uv); }
    const m = new THREE.Mesh(g, mat); m.position.set(x, y, z); m.castShadow = shadow; m.receiveShadow = true; scene.add(m); if (solid) solids.push(m); if (block) blocks.push([x - w / 2, x + w / 2, z - d / 2, z + d / 2]); return m;
  }
  const { x: X, h: Hh } = HALL;
  // 殼體
  const floor = box(22, .3, 22, M.floor, 0, -.15, 2, { uv: 1.8, shadow: false }); floor.userData.walk = true;
  box(22.8, .35, 22.8, M.conc, 0, Hh + .175, 2, { uv: 3 });
  box(.4, Hh, 22.4, M.conc, -X - .2, Hh / 2, 2, { uv: 2.6 }); box(.4, Hh, 22.4, M.conc, X + .2, Hh / 2, 2, { uv: 2.6 });
  box(22, Hh, .4, M.ink, 0, Hh / 2, 13.2, { uv: .7 });
  box(15, Hh, .3, M.ink, 0, Hh / 2, 7, { uv: .7, block: true });
  box(.06, 4.6, 7.4, M.wood, X - .04, 2.35, -4.9, { uv: 1.6, shadow: false }); // 音管後的胡桃木牆
  box(.008, Hh, 5.7, M.ink, -X + .004, Hh / 2, 10.1, { uv: .7, shadow: false }); // 收藏牆深色底
  // 天花木格柵
  const sl = new THREE.InstancedMesh(new THREE.BoxGeometry(.055, .24, 14.6), M.wood, 45), mt = new THREE.Matrix4(); for (let i = 0; i < 45; i++) sl.setMatrixAt(i, mt.makeTranslation(-7.04 + i * .32, Hh - .14, -1.3)); sl.castShadow = false; scene.add(sl);
  // 光帶
  const strip = glow(0xffdcb4, 3.6), cove = [];
  const st = (w, d, x, y, z, h = .025) => { const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), strip); m.position.set(x, y, z); scene.add(m); cove.push(m); };
  st(.03, 15, -7.4, Hh - .03, -1.4); st(.03, 15, 7.4, Hh - .03, -1.4); st(20, .03, 0, Hh - .02, 10.1); st(15, .02, 0, .03, 6.83); st(21, .02, 0, .03, 12.97);
  // 玻璃立面：中央開口通往露台
  const glass = new THREE.MeshPhysicalMaterial({ color: 0xbfd4dd, transparent: true, opacity: .1, roughness: .03, metalness: 0, envMapIntensity: 1.6, depthWrite: false });
  for (const s of [-1, 1]) { const g = new THREE.Mesh(new THREE.BoxGeometry(9.2, Hh, .03), glass); g.position.set(s * 6.4, Hh / 2, -9); scene.add(g); blocks.push(s < 0 ? [-11, -1.8, -9.15, -8.85] : [1.8, 11, -9.15, -8.85]); }
  for (const x of [-11, -7.93, -4.87, -1.8, 1.8, 4.87, 7.93, 11]) box(.07, Hh, .16, M.black, x, Hh / 2, -9);
  box(22, .12, .2, M.black, 0, Hh - .06, -9);
  // 露台、無邊際泳池、海
  const deck = box(24, .25, 4.2, M.trav, 0, -.13, -11.2, { uv: 1.4 }); deck.userData.walk = true;
  box(24, 2, .25, M.trav, 0, -1.2, -13.2, { uv: 1.4 }); box(25, .3, 5.2, M.conc, 0, Hh + .2, -11.4, { uv: 3 });
  const waterMat = (calm, tint) => new THREE.ShaderMaterial({ uniforms: { ...shared, uCalm: { value: calm }, uTint: { value: new THREE.Color(tint) } },
    vertexShader: 'varying vec3 vW;void main(){vec4 w=modelMatrix*vec4(position,1.);vW=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;}',
    fragmentShader: `varying vec3 vW;uniform float uCalm;uniform vec3 uTint;${SKY}
      float wv(vec2 p){return vn(p*vec2(.9,1.6)+uTime*vec2(.35,.5))+.5*vn(p*vec2(2.3,3.7)-uTime*vec2(.5,.3))+.25*vn(p*6.1+uTime*.9);}
      void main(){vec3 V=normalize(vW-cameraPosition);float dist=length(vW-cameraPosition);vec2 p=vW.xz*mix(.55,1.3,uCalm);float e=.06,a=wv(p),k=mix(.42,.075,uCalm)/(1.+dist*.012);
      vec3 N=normalize(vec3(-(wv(p+vec2(e,0.))-a)/e*k,1.,-(wv(p+vec2(0.,e))-a)/e*k));vec3 R=reflect(V,N);R.y=abs(R.y)+.015;R=normalize(R);
      float F=.03+.97*pow(1.-max(dot(-V,N),0.),5.);float s=max(dot(R,uSun),0.);
      vec3 c=mix(uTint*mix(1.,.25,uNight),skyBase(R),F)+mix(vec3(3.,1.5,.6),vec3(.6,.7,.9),uNight)*pow(s,500.)*(.5+F);
      c=mix(c,skyBase(normalize(vec3(V.x,.01,V.z)))*.72,smoothstep(60.,420.,dist));gl_FragColor=vec4(c,1.);}` });
  const pool = new THREE.Mesh(new THREE.PlaneGeometry(24, 6).rotateX(-Math.PI / 2), waterMat(1, 0x0c3a42)); pool.position.set(0, -.07, -16.3); scene.add(pool);
  const poolGlow = new THREE.Mesh(new THREE.BoxGeometry(24, .015, .03), glow(0x8fd8e0, 2.4)); poolGlow.position.set(0, -.045, -13.31); scene.add(poolGlow);
  const sea = new THREE.Mesh(new THREE.PlaneGeometry(1600, 900).rotateX(-Math.PI / 2), waterMat(0, 0x061a26)); sea.position.set(0, -9, -470); scene.add(sea);
  const sky = new THREE.Mesh(new THREE.SphereGeometry(900, 48, 32), new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, uniforms: shared, vertexShader: 'varying vec3 vD;void main(){vD=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: `varying vec3 vD;${SKY}\nvoid main(){gl_FragColor=vec4(skyFull(normalize(vD)),1.);}` })); sky.frustumCulled = false; scene.add(sky);
  // 起居區
  const rb = (w, h, d, r, mat, x, y, z) => { const m = new THREE.Mesh(new RoundedBoxGeometry(w, h, d, 4, r), mat); m.position.set(x, y, z); m.castShadow = m.receiveShadow = true; scene.add(m); return m; };
  const rug = box(4.6, .025, 3, M.rug, 0, .013, 1.4, { uv: .5, solid: false, shadow: false }); rug.userData.walk = true; solids.push(rug);
  rb(3, .3, 1, .08, M.sofa, 0, .3, 2.1); rb(3, .5, .26, .1, M.sofa, 0, .62, 2.5); for (const s of [-1, 1]) { rb(.24, .42, 1, .09, M.sofa, s * 1.5, .46, 2.1); rb(1.3, .17, .8, .07, M.sofa, s * .67, .52, 2.0); } rb(.5, .42, .16, .07, M.leather, -1.05, .78, 2.27).rotation.x = -.25;
  box(2.9, .1, .9, M.black, 0, .08, 2.1, { solid: false }); blocks.push([-1.7, 1.7, 1.55, 2.7]);
  rb(1.5, .28, .7, .03, M.trav, 0, .17, .65); blocks.push([-.8, .8, .25, 1.05]); rb(.34, .035, .25, .008, M.leather, -.3, .33, .65).rotation.y = .3; rb(.3, .03, .22, .008, M.white, -.29, .36, .65).rotation.y = -.1;
  const bowl = new THREE.Mesh(new THREE.LatheGeometry([[0, 0], [.07, .005], [.13, .05], [.17, .11], [.162, .11], [.12, .055], [0, .02]].map(p => new THREE.Vector2(...p)), 48), M.brass); bowl.position.set(.38, .31, .62); bowl.castShadow = true; scene.add(bowl);
  const lampPole = new THREE.Mesh(new THREE.CylinderGeometry(.012, .012, 1.7, 12), M.brass); lampPole.position.set(2.2, .86, 2.3); scene.add(lampPole);
  const globe = new THREE.Mesh(new THREE.SphereGeometry(.17, 32, 24), glow(0xffdcae, 3.2)); globe.position.set(2.2, 1.82, 2.3); scene.add(globe);
  // 橄欖樹
  { const r = rng(77), bark = std({ color: 0x4d4136, roughness: .95 }), leaves = [], up = new THREE.Vector3(0, 1, 0), root = new THREE.Vector3(-9.7, .55, 2.5);
    const grow = (p, d, len, rad, k) => { const q = p.clone().addScaledVector(d, len), m = new THREE.Mesh(new THREE.CylinderGeometry(rad * .68, rad, len, 7), bark); m.position.copy(p).lerp(q, .5); m.quaternion.setFromUnitVectors(up, d); m.castShadow = true; scene.add(m);
      if (k <= 2) for (let i = 0; i < 42; i++) leaves.push(q.clone().add(new THREE.Vector3(r() - .5, r() - .4, r() - .5).multiplyScalar(.75)));
      if (k) for (let i = 0; i < (k > 3 ? 2 : 3); i++) grow(q, d.clone().add(new THREE.Vector3(r() - .5, r() * .5, r() - .5).multiplyScalar(1.25)).normalize(), len * (.68 + r() * .16), rad * .66, k - 1); };
    grow(root, new THREE.Vector3(.08, 1, -.05).normalize(), 1.05, .075, 4);
    const lm = new THREE.InstancedMesh(new THREE.SphereGeometry(1, 5, 3).scale(.012, .05, .003), std({ color: 0x74825a, roughness: .7 }), leaves.length), o = new THREE.Object3D(); leaves.forEach((p, i) => { o.position.copy(p); o.rotation.set(r() * 6, r() * 6, r() * 6); o.scale.setScalar(.7 + r() * .8); o.updateMatrix(); lm.setMatrixAt(i, o.matrix); }); lm.castShadow = true; scene.add(lm);
    const pot = new THREE.Mesh(new THREE.CylinderGeometry(.55, .42, .6, 48), M.conc); pot.position.set(-9.7, .3, 2.5); pot.castShadow = pot.receiveShadow = true; scene.add(pot); blocks.push([-10.3, -9.1, 1.9, 3.1]); }
  // 拋光地坪反射
  const mirror = new Reflector(new THREE.PlaneGeometry(22, 22), { textureWidth: 1024, textureHeight: 1024, multisample: 0, clipBias: .001, shader: { name: 'floorMirror', uniforms: { tDiffuse: { value: null }, color: { value: null }, textureMatrix: { value: null }, uMap: { value: T.floor } },
    vertexShader: 'uniform mat4 textureMatrix;varying vec4 vUv;varying vec3 vW;void main(){vUv=textureMatrix*vec4(position,1.);vW=(modelMatrix*vec4(position,1.)).xyz;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: `uniform sampler2D tDiffuse,uMap;varying vec4 vUv;varying vec3 vW;void main(){vec2 u=vUv.xy/vUv.w;float g=texture2D(uMap,vW.xz/1.8).g;vec3 c=vec3(0.);float w=0.;
      for(int i=0;i<12;i++){float a=float(i)*2.4,r=sqrt(float(i)/12.);vec2 o=vec2(cos(a),sin(a)*1.9)*r*.006;c+=min(texture2D(tDiffuse,u+o).rgb,vec3(4.));w+=1.;}
      c/=w;float F=.05+.75*pow(1.-max(normalize(cameraPosition-vW).y,0.),3.5);gl_FragColor=vec4(c*F*(.55+g*.9),1.);}` } });
  mirror.rotation.x = -Math.PI / 2; mirror.position.set(0, .003, 2); mirror.material.transparent = true; mirror.material.blending = THREE.AdditiveBlending; mirror.material.depthWrite = false; scene.add(mirror);

  // 燈光
  const sun = new THREE.DirectionalLight(0xffb684, 2.9); sun.position.copy(shared.uSun.value).multiplyScalar(40).add(new THREE.Vector3(0, 4, 0)); sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); Object.assign(sun.shadow.camera, { left: -16, right: 16, top: 11, bottom: -9, near: 5, far: 75 }); sun.shadow.bias = -.0006; sun.shadow.normalBias = .03; scene.add(sun);
  const hemi = new THREE.HemisphereLight(0x93a4cc, 0x54504e, .55); scene.add(hemi);
  const spots = [];
  const spot = (x, y, z, tx, ty, tz, i, ang, shadow, col = 0xfff1e2) => { const l = new THREE.SpotLight(col, i, 14, ang, .75, 1.6); l.position.set(x, y, z); l.target.position.set(tx, ty, tz); if (shadow) { l.castShadow = true; l.shadow.mapSize.set(1024, 1024); l.shadow.bias = -.0004; l.shadow.normalBias = .02; l.shadow.camera.near = .5; } scene.add(l, l.target); spots.push(l); return l; };
  spot(-5.5, 5, .6, -5.5, .9, -1, 95, .42, true); spot(5.5, 5, .6, 5.5, .9, -1, 95, .42, true); spot(0, 5, -4.9, 0, .5, -4.8, 45, .5, true, 0xcfe4ff);
  spot(7.4, 5, -4.9, 10.8, 1.6, -4.9, 70, .85, false); spot(0, 5, 3.9, 0, 1.6, 7, 75, 1.05, false); spot(-4.6, 5, 10, -4.6, 1.4, 13, 60, 1.1, false); spot(4.6, 5, 10, 4.6, 1.4, 13, 60, 1.1, false); spot(0, 5, 10.2, 0, 1.5, 7, 60, 1.1, false); spot(-7.6, 5, 10, -11, 1.9, 10, 75, .8, false);
  const lampL = new THREE.PointLight(0xffc88c, 7, 7, 1.8); lampL.position.set(2.2, 1.82, 2.3); scene.add(lampL);

  // 用現場畫面烘焙環境反射
  const pm = new THREE.PMREMGenerator(renderer); let env;
  function bake() {
    const old = env, cube = new THREE.WebGLCubeRenderTarget(256, { type: THREE.HalfFloatType }), cc = new THREE.CubeCamera(.1, 2000, cube), vis = mirror.visible; mirror.visible = false;
    renderer.shadowMap.needsUpdate = true; cc.position.set(0, 2, -1.5); scene.add(cc); cc.update(renderer, scene); if (!old) { env = pm.fromCubemap(cube.texture); scene.environment = env.texture; cc.update(renderer, scene); env.dispose(); }
    env = pm.fromCubemap(cube.texture); scene.environment = env.texture; scene.environmentIntensity = 1; scene.remove(cc); cube.dispose(); old?.dispose(); mirror.visible = vis;
  }
  function setNight(n) { shared.uNight.value = n ? 1 : 0; sun.color.set(n ? 0x8fb0e8 : 0xffb684); sun.intensity = n ? .55 : 2.9; hemi.intensity = n ? .2 : .55; bake(); }
  return { solids, blocks, mirror, M, bake, setNight, box, T };
}
