// The wave surface. One function, written twice: GLSL for drawing, JS for riding.
// Render space is the wave's own frame: x runs along the crest (surfer travels +x),
// z = 0 is the crest line and +z points to shore, y is up. "s" is the distance behind the breaking point.
import * as THREE from './three.module.min.js';
import { META, A64, B64 } from './wave-data.js';

export const M = META, NU = META.NU, NR = META.R, C = META.C;
const bytes = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
export const A = new Float32Array(bytes(A64).buffer);
const Bh = new Uint16Array(bytes(B64).buffer);

// ---- sea level ------------------------------------------------------------------------
// The simulation is of a wave in deep water, whose trough lies as far below the calm sea as its crest stands above it.
// Over a reef the wave stands up out of water that stays level. Every column of water is moved up or down as a whole,
// so the face, the lip and the barrel keep their shape while the water in front becomes flat and the back runs out behind.
{
  const NZ = 601, Z0 = -75, DZ = .25, S = [], low = new Float32Array(NR), IC = META.IC; const ease = (a, b, x) => { x = Math.min(1, Math.max(0, (x - a) / (b - a))); return x * x * (3 - 2 * x); };
  const blur = (v, n, k, w) => { const o = new Float32Array(n), g = []; let sum = 0; for (let i = -w; i <= w; i++) { const e = Math.exp(-i * i / (2 * k * k)); g.push(e); sum += e; } for (let i = 0; i < n; i++) { let q = 0; for (let j = -w; j <= w; j++) q += g[j + w] * v[Math.min(n - 1, Math.max(0, i + j))]; o[i] = q / sum; } return o; };
  for (let r = 0; r < NR; r++) { let m = 0; for (let u = IC; u < NU; u++) m = Math.min(m, A[(r * NU + u) * 4 + 1]); low[r] = m; }
  const drop = blur(low, NR, 4, 12);
  for (let r = 0; r < NR; r++) {
    const at = (u, c) => A[(r * NU + u) * 4 + c]; let foot = META.INNER, fy = 9; for (let u = r < 80 ? META.INNER : META.LAND; u < NU - META.NE; u++) if (at(u, 1) < fy) { fy = at(u, 1); foot = u; }
    const f = new Float32Array(NZ); let u = foot, b = IC; const zf = at(foot, 0), zc = at(IC, 0);
    for (let i = 0; i < NZ; i++) { const z = Z0 + i * DZ; if (z <= zf) { f[i] = drop[r]; continue; } while (u < NU - 2 && at(u + 1, 0) < z) u++; const q = Math.min(1, (z - at(u, 0)) / Math.max(1e-6, at(u + 1, 0) - at(u, 0))); f[i] = at(u, 1) + (at(u + 1, 1) - at(u, 1)) * q; }
    for (let i = NZ - 1; i >= 0; i--) { const z = Z0 + i * DZ; if (z > zc - 2) continue; while (b > 1 && at(b - 1, 0) > z) b--; const q = Math.min(1, (at(b, 0) - z) / Math.max(1e-6, at(b, 0) - at(b - 1, 0))), y = at(b, 1) + (at(b - 1, 1) - at(b, 1)) * q, e = ease(-2, -48, z - zc); f[i] = drop[r] * (1 - e) + e * y; }
    S.push(blur(f, NZ, 4, 12));
  }
  for (let i = 0; i < NZ; i++) { const c = blur(S.map(f => f[i]), NR, 2, 6); for (let r = 0; r < NR; r++) S[r][i] = c[r]; }
  for (let r = 0; r < NR; r++) for (let u = 0; u < NU; u++) { const k = (r * NU + u) * 4, z = A[k], q = (z - Z0) / DZ, i = Math.floor(q); A[k + 1] -= .97 * (i < 0 || i > NZ - 2 ? A[k + 1] : S[r][i] + (S[r][i + 1] - S[r][i]) * (q - i)); }
}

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
// ---- how the water itself moves ---------------------------------------------------------
// Seen from the wave, the sea streams toward it and climbs the face. The marks on the water (foam, ripples, the board's track)
// follow the path of the simulated water, but its pace is held to what a wave of this size shows: the simulation played at the
// speed of the break would race up the bottom of the face. "label" tells which piece of water is at (s, column); it slides by FLOW each second.
const LS = .5, NL = Math.round((S1 - S0) / LS) + 1, VN = 6.06, pace = w => w > 0 ? 5.6 * (1 - Math.exp(-w / 4.6)) : w * 1.2;
export const FLOW = pace(C), lab = new Float32Array(NU * NL);
{
  const q = [0, 0, 0, 0], prof = s => { const e = stageAt(s); for (let k = 0; k < 4; k++) q[k] = e[k]; const j = q[0] | 0, f = q[0] - j, P = new Float32Array(NU * 3 + 1), zs = .55 + .45 * q[2], T = C * q[1]; for (let u = 0; u < NU; u++) { const a = (j * NU + u) * 4, b = a + NU * 4; P[u * 3] = (A[a] + (A[b] - A[a]) * f) * zs + q[3]; P[u * 3 + 1] = (A[a + 1] + (A[b + 1] - A[a + 1]) * f) * q[2]; P[u * 3 + 2] = A[a + 2] + (A[b + 2] - A[a + 2]) * f - T; } P[NU * 3] = zs; return P; };
  const h = LS / VN, w = new Float32Array(NU), g = new Float32Array(NU), sig = new Float32Array(NU), m = new Float32Array(NU); let p = prof(S0), L = new Float32Array(NU), N = new Float32Array(NU); { let e = NU - 1; while (p[e * 3] > 60) e--; for (let u = 0; u < NU; u++) L[u] = p[e * 3] + (p[u * 3 + 2] - p[e * 3 + 2]) * p[NU * 3]; } lab.set(L, 0);
  for (let i = 1; i < NL; i++) {
    const n = prof(S0 + i * LS);
    for (let u = 0; u < NU; u++) { // how far along the surface the water at each column has come in one step, in metres
      const a = Math.max(0, u - 2) * 3, b = Math.min(NU - 1, u + 2) * 3, c = u * 3, tz = (p[b] + n[b] - p[a] - n[a]) / 2, ty = (p[b + 1] + n[b + 1] - p[a + 1] - n[a + 1]) / 2, l = Math.hypot(tz, ty) || 1e-4;
      const grid = ((n[c] - p[c]) * tz + (n[c + 1] - p[c + 1]) * ty) / l / h, dm = (n[c + 2] - p[c + 2]) / h + C, st = Math.max(.12, (p[b + 2] + n[b + 2] - p[a + 2] - n[a + 2]) / 2 / l * p[NU * 3]);
      w[u] = pace(Math.max(-3, Math.min(14, dm / st - grid))); g[u] = grid * h; sig[u] = u ? sig[u - 1] + Math.hypot(p[c] - p[c - 3], p[c + 1] - p[c - 2]) : 0; }
    for (let k = 0; k < 2; k++) { let q = 0; for (let u = 0; u < NU; u++) m[u] = q += w[u]; for (let u = 0; u < NU; u++) { const a = Math.max(-1, u - 6), b = Math.min(NU - 1, u + 5); w[u] = (m[b] - (a < 0 ? 0 : m[a])) / (b - a); } }
    // slopes for a smooth curve through the old marks, then read it where the water came from
    for (let u = 0; u < NU; u++) { const a = Math.max(0, u - 1), b = Math.min(NU - 1, u + 1); m[u] = (L[b] - L[a]) / Math.max(1e-5, sig[b] - sig[a]); }
    for (let u = 0, j = 0; u < NU; u++) {
      const z = n[u * 3]; if (z > 60) { N[u] = z; continue; } const at = Math.max(0, Math.min(sig[NU - 1] - 1e-3, sig[u] + w[u] * h + g[u])); while (j < NU - 2 && sig[j + 1] < at) j++; while (j > 0 && sig[j] > at) j--;
      const d = Math.max(1e-5, sig[j + 1] - sig[j]), f = (at - sig[j]) / d, f2 = f * f, f3 = f2 * f; N[u] = (2 * f3 - 3 * f2 + 1) * L[j] + (f3 - 2 * f2 + f) * d * m[j] + (3 * f2 - 2 * f3) * L[j + 1] + (f3 - f2) * d * m[j + 1] - FLOW * h; }
    // once the lip has come down the water under it is torn up: in front the marks stay evenly spread, counted in from the beach
    if (S0 + i * LS > 10.5) for (let u = NU - 2; u > META.TIP; u--) { const d = Math.max(1e-4, Math.hypot(n[u * 3 + 3] - n[u * 3], n[u * 3 + 4] - n[u * 3 + 1])); N[u] = N[u + 1] - d * Math.max(.6, Math.min(1.5, (N[u + 1] - N[u]) / d)); }
    lab.set(N, i * NU); [L, N] = [N, L]; p = n;
  }
}
function labelAt(s, u) { const f = Math.max(0, Math.min(NL - 1.001, (s - S0) / LS)), i = f | 0, t = f - i, j = Math.min(NU - 2, u | 0), k = u - j, a = i * NU + j, b = a + NU; return (lab[a] * (1 - k) + lab[a + 1] * k) * (1 - t) + (lab[b] * (1 - k) + lab[b + 1] * k) * t; }
// smooth position on the big shape. u is a (fractional) column.
// Where the reef ends (world x) the sea gets deep. The break fades out over the next stretch and the wave runs on as a swell, sinking away.
const DEEP = 30; export const reef = { end: 1e9, fade: 0 }; // fade: 0 to 1 as the swell settles after the reef has run out
export const deepAt = x => { x = Math.min(1, Math.max(0, (x - reef.end) / DEEP)); return x * x * (3 - 2 * x); };
const calm = s => -9 - 3 * Math.log(1 + Math.exp(Math.min(60, -(s + 9) / 3))), sink = s => { s = Math.min(1, Math.max(0, (s + 6) / 50)); return 1 - .68 * s * s * (3 - 2 * s); };
export function surf(xw, u, xb, out) {
  const s = xb - xw + wob(xw), e = deepAt(xw); u = Math.max(0, Math.min(NU - 1.001, u)); const i = u | 0, fu = u - i; let z = 0, y = 0, l = 0, f = 0, sv = 0, rv = 0;
  for (let n = 0; n < 2; n++) { const w = n ? e : 1 - e; if (!w) continue; const sn = n ? calm(s) : s, q = stageAt(sn), r = q[0], hs = q[2] * (1 + .05 * Math.sin(xw * .07)) * (n ? sink(s) * (1 - .42 * reef.fade) : 1), zo = q[3], j = r | 0, fr = r - j;
    const a = (j * NU + i) * 4, b = a + 4, c = a + NU * 4, d = c + 4, w0 = (1 - fu) * (1 - fr), w1 = fu * (1 - fr), w2 = (1 - fu) * fr, w3 = fu * fr;
    z += w * ((A[a] * w0 + A[b] * w1 + A[c] * w2 + A[d] * w3) * (.55 + .45 * hs) + zo); y += w * (A[a + 1] * w0 + A[b + 1] * w1 + A[c + 1] * w2 + A[d + 1] * w3) * hs; if (!n) f = w * (A[a + 3] * w0 + A[b + 3] * w1 + A[c + 3] * w2 + A[d + 3] * w3); l += w * labelAt(sn, u); sv += w * sn; rv += w * r; }
  out.x = xw; out.y = y; out.z = z; out.label = l; out.foam = f; out.s = sv; out.row = rv; return out;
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
  tC: { value: tex(arc, NU, NR, THREE.FloatType) }, tL: { value: tex(lab, NU, NL, THREE.FloatType, THREE.RedFormat) }, tS: { value: tex(stage, NS, 1, THREE.FloatType) },
};

export const GLSL_WAVE = /* glsl */`
uniform highp sampler2D tA, tB, tC, tS, tL;
uniform float uXb, uCt;           // breaking point (world x), wave travel
const float NUf = ${NU}.0; const int NUi = ${NU};
float wob(float x){ return 1.5*sin(x*.11+1.3)+.9*sin(x*.247+.5)+.28*sin(x*.9+2.)+.12*sin(x*2.1)+.06*sin(x*4.7); }
vec4 stageAt(float s){ float f=clamp((s-(${S0}.))/(${S1 - S0}.)*${NS - 1}.,0.,${NS - 1}.-.001); int i=int(f); return mix(texelFetch(tS,ivec2(i,0),0),texelFetch(tS,ivec2(i+1,0),0),f-float(i)); }
vec4 rowMix(sampler2D t,int u,float r){ int j=int(r); return mix(texelFetch(t,ivec2(u,j),0),texelFetch(t,ivec2(u,j+1),0),r-float(j)); }
float labelAt(float s,int u){ float f=clamp((s-(${S0}.))/${LS},0.,${NL - 1}.-.001); int i=int(f); return mix(texelFetch(tL,ivec2(u,i),0).r,texelFetch(tL,ivec2(u,i+1),0).r,f-float(i)); }
uniform float uXe, uFade;
float deepAt(float x){ return smoothstep(uXe,uXe+${DEEP}.,x); }
struct Surf{ vec3 p; float label; float foam; float s; float row; float row2; float e; };
// long swells rolling in behind the wave and the broken-up water in front of it
float farSwell(float x,float z,float t){
  float zw=z-uCt*0.; float m=smoothstep(16.,60.,-z), f=smoothstep(14.,40.,z);
  float a=.85*pow(.5+.5*sin(z*.0785+.6*sin(x*.011)+1.1),2.4)*m;
  a+=(.16*sin(z*.21+x*.05+t*.5)+.10*sin(z*.34-x*.11+t*.7+1.))*(m+.55*f);
  a+=.10*sin(x*.31+z*.17+t*.9)*(m+f*.6);
  return a;
}
uniform float uTime;
vec4 onePart(float s,float xw,int u,float k,out float label,out float row){ vec4 q=stageAt(s); row=q.x; float hs=q.z*(1.+.05*sin(xw*.07))*k; vec4 a=rowMix(tA,u,q.x); label=labelAt(s,u); return vec4(a.y*hs,a.x*(.55+.45*hs)+q.w,a.w,s); }
Surf surfAt(float xw,int u){
  Surf o; float s=uXb-xw+wob(xw); o.e=deepAt(xw); vec4 v=vec4(0.); float l=0.; o.row=o.row2=0.; o.label=0.;
  if(o.e<1.) v=onePart(s,xw,u,1.,o.label,o.row);
  if(o.e>0.){ vec4 b=onePart(-9.-3.*log(1.+exp(min(60.,-(s+9.)/3.))),xw,u,(1.-.68*smoothstep(-6.,44.,s))*(1.-.42*uFade),l,o.row2); b.z=0.; v=mix(v,b,o.e); o.label=mix(o.label,l,o.e); }
  o.p=vec3(xw,v.x,v.y); o.foam=v.z; o.s=v.w;
  o.p.y+=farSwell(xw,o.p.z,uTime); return o; }
// the same blend for the other tables
vec4 tabAt(sampler2D t,int u,Surf s){ vec4 v=vec4(0.); if(s.e<1.) v=rowMix(t,u,s.row); if(s.e>0.) v=mix(v,rowMix(t,u,s.row2),s.e); return v; }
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
