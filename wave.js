// The wave surface. One function, written twice: GLSL for drawing, JS for riding.
// Render space is the wave's own frame: x runs along the crest (surfer travels +x),
// z = 0 is the crest line and +z points to shore, y is up. "s" is the distance behind the breaking point.
import * as THREE from './three.module.min.js';
import { META, A64, B64 } from './wave-data.js';

export const M = META, NU = META.NU, NR = META.R, C = META.C;
const bytes = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
export const A = new Float32Array(bytes(A64).buffer);
const Bh = new Uint16Array(bytes(B64).buffer);

// ---- breaking stage along the crest -------------------------------------------------
const KEYS = [[-120,0],[-40,4],[-22,9],[-12,15],[-5.5,22],[-2.2,31],[.2,41],[2.6,51],[5.4,61],[8.7,71],[12.2,83],[14.4,89],[19,103],[27,120],[42,135],[80,143]];
export const S0 = -120, S1 = 120, NS = 1024;
const V0 = 7.6;
export const stage = new Float32Array(NS * 4);
{
  const at = s => { let i = 0; while (i < KEYS.length - 2 && KEYS[i + 1][0] < s) i++; const [a, p] = KEYS[i], [b, q] = KEYS[i + 1]; return p + (q - p) * Math.min(1, Math.max(0, (s - a) / (b - a))); };
  const Tpre = r => { r = Math.max(0, Math.min(META.RPRE - 1, r)); const i = Math.min(META.RPRE - 2, r | 0); return META.Ts[i] + (META.Ts[i + 1] - META.Ts[i]) * (r - i); };
  const smooth = (a, b, x) => { x = Math.min(1, Math.max(0, (x - a) / (b - a))); return x * x * (3 - 2 * x); };
  for (let i = 0; i < NS; i++) {
    const s = S0 + (S1 - S0) * i / (NS - 1);
    let r = 0, w = 0; for (let k = -8; k <= 8; k++) { const g = Math.exp(-k * k / 18); r += g * at(s + k * .35); w += g; } r /= w;
    stage[i * 4] = Math.min(NR - 1.001, r);
    stage[i * 4 + 1] = Tpre(r) + Math.max(0, s - 12) / V0;                      // simulated time, drives how water has been stretched
    stage[i * 4 + 2] = (1 - .62 * smooth(10, 95, -s)) * (1 - .5 * smooth(35, 110, s)); // height along the line
    stage[i * 4 + 3] = -.0022 * Math.pow(Math.max(0, -s - 8), 1.75);            // the shoulder bends away
  }
}
export function wob(x) { return 1.5 * Math.sin(x * .11 + 1.3) + .9 * Math.sin(x * .247 + .5) + .28 * Math.sin(x * .9 + 2) + .12 * Math.sin(x * 2.1) + .06 * Math.sin(x * 4.7); }
const st = [0, 0, 0, 0];
export function stageAt(s) {
  let f = (s - S0) / (S1 - S0) * (NS - 1); f = Math.max(0, Math.min(NS - 1.001, f)); const i = f | 0, t = f - i;
  for (let k = 0; k < 4; k++) st[k] = stage[i * 4 + k] * (1 - t) + stage[(i + 1) * 4 + k] * t; return st;
}
// smooth position on the big shape. u is a (fractional) column.
export function surf(xw, u, xb, out) {
  const s = xb - xw + wob(xw), q = stageAt(s), r = q[0], hs = q[2] * (1 + .05 * Math.sin(xw * .07)), zo = q[3];
  u = Math.max(0, Math.min(NU - 1.001, u)); const i = u | 0, fu = u - i, j = r | 0, fr = r - j;
  const a = (j * NU + i) * 4, b = a + 4, c = a + NU * 4, d = c + 4, w0 = (1 - fu) * (1 - fr), w1 = fu * (1 - fr), w2 = (1 - fu) * fr, w3 = fu * fr;
  const g = k => A[a + k] * w0 + A[b + k] * w1 + A[c + k] * w2 + A[d + k] * w3;
  out.z = g(0) * (.55 + .45 * hs) + zo; out.y = g(1) * hs; out.x = xw; out.label = g(2) - C * q[1]; out.foam = g(3); out.s = s; out.row = r; return out;
}
const tex = (data, w, h, type, fmt = THREE.RGBAFormat, lin = false) => { const t = new THREE.DataTexture(data, w, h, fmt, type); t.minFilter = t.magFilter = lin ? THREE.LinearFilter : THREE.NearestFilter; t.needsUpdate = true; return t; };
const arc = new Float32Array(NU * NR * 4);
for (let r = 0; r < NR; r++) {
  let q = 0; const o = r * NU, ic = META.IC;
  for (let i = 1; i < NU; i++) { const k = (o + i) * 4, d = Math.hypot(A[k] - A[k - 4], A[k + 1] - A[k - 3]); q += d; arc[k] = q; arc[k + 1] = Math.abs(A[k + 2] - A[k - 2]) / Math.max(d, 1e-4); }
  const c = arc[(o + ic) * 4]; for (let i = 0; i < NU; i++) arc[(o + i) * 4] -= c;
}
export const uniforms = {
  tA: { value: tex(A, NU, NR, THREE.FloatType) }, tB: { value: tex(Bh, NU, NR, THREE.HalfFloatType) },
  tC: { value: tex(arc, NU, NR, THREE.FloatType) }, tS: { value: tex(stage, NS, 1, THREE.FloatType) },
};

export const GLSL_WAVE = /* glsl */`
uniform highp sampler2D tA, tB, tC, tS;
uniform float uXb, uCt;           // breaking point (world x), wave travel
const float NUf = ${NU}.0; const int NUi = ${NU};
float wob(float x){ return 1.5*sin(x*.11+1.3)+.9*sin(x*.247+.5)+.28*sin(x*.9+2.)+.12*sin(x*2.1)+.06*sin(x*4.7); }
vec4 stageAt(float s){ float f=clamp((s-(${S0}.))/(${S1 - S0}.)*${NS - 1}.,0.,${NS - 1}.-.001); int i=int(f); return mix(texelFetch(tS,ivec2(i,0),0),texelFetch(tS,ivec2(i+1,0),0),f-float(i)); }
vec4 rowMix(sampler2D t,int u,float r){ int j=int(r); return mix(texelFetch(t,ivec2(u,j),0),texelFetch(t,ivec2(u,j+1),0),r-float(j)); }
struct Surf{ vec3 p; float label; float foam; float s; float row; };
// long swells rolling in behind the wave and the broken-up water in front of it
float farSwell(float x,float z,float t){
  float zw=z-uCt*0.; float m=smoothstep(16.,60.,-z), f=smoothstep(14.,40.,z);
  float a=.85*pow(.5+.5*sin(z*.0785+.6*sin(x*.011)+1.1),2.4)*m;
  a+=(.16*sin(z*.21+x*.05+t*.5)+.10*sin(z*.34-x*.11+t*.7+1.))*(m+.55*f);
  a+=.10*sin(x*.31+z*.17+t*.9)*(m+f*.6);
  return a;
}
uniform float uTime;
Surf surfAt(float xw,int u){
  Surf o; o.s=uXb-xw+wob(xw); vec4 q=stageAt(o.s); o.row=q.x; float hs=q.z*(1.+.05*sin(xw*.07));
  vec4 a=rowMix(tA,u,q.x); o.p=vec3(xw,a.y*hs,a.x*(.55+.45*hs)+q.w); o.label=a.z-${C.toFixed(5)}*q.y; o.foam=a.w;
  o.p.y+=farSwell(xw,o.p.z,uTime); return o; }
`;

// ---- mesh: columns along the profile, rows along the crest ---------------------------
export function waveGeometry(quality = 1) {
  const xs = []; const d0 = .16 / quality; let x = 0, d = d0;
  const right = [0]; while (x < 3200) { x += d; if (x > 9) d *= x > 40 ? 1.12 : 1.03; right.push(x); }
  const left = []; x = 0; d = d0; while (x < 3200) { x += d; if (x > 34) d *= x > 70 ? 1.13 : 1.04; left.push(-x); }
  const cols = left.reverse().concat(right); const nx = cols.length;
  const step = quality < .8 ? 2 : 1; const us = []; for (let u = 0; u < NU; u++) if (step === 1 || u % 2 === 0 || (u > META.TIP - 14 && u < META.TIP + 14)) us.push(u); if (us[us.length - 1] !== NU - 1) us.push(NU - 1);
  const nu = us.length, pos = new Float32Array(nx * nu * 3); let k = 0;
  for (let i = 0; i < nx; i++) for (let j = 0; j < nu; j++) { pos[k++] = cols[i]; pos[k++] = us[j]; pos[k++] = 0; }
  const idx = new Uint32Array((nx - 1) * (nu - 1) * 6); k = 0;
  for (let i = 0; i < nx - 1; i++) for (let j = 0; j < nu - 1; j++) { const a = i * nu + j, b = a + 1, c = a + nu, e = c + 1; idx[k++] = a; idx[k++] = b; idx[k++] = c; idx[k++] = b; idx[k++] = e; idx[k++] = c; }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setIndex(new THREE.BufferAttribute(idx, 1));
  g.boundingSphere = new THREE.Sphere(new THREE.Vector3(), 1e5); g.userData = { nx, nu }; return g;
}
