// The white line a board leaves. It is tied to the water, so the wave carries it up the face.
import * as THREE from './three.module.min.js';
import { surf, M, C } from './wave.js';
const NT = 130, o = {}; let uAt = 0; const V = () => new THREE.Vector3(), p0 = V(), p1 = V();
export function makeTrail(shared) {
  const g = new THREE.BufferGeometry(), pos = new Float32Array(NT * 2 * 3), at = new Float32Array(NT * 2 * 4), idx = []; for (let i = 0; i < NT - 1; i++) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); } g.setAttribute('position', new THREE.BufferAttribute(pos, 3).setUsage(THREE.DynamicDrawUsage)); g.setAttribute('at', new THREE.BufferAttribute(at, 4).setUsage(THREE.DynamicDrawUsage)); g.setIndex(idx);
  const mesh = new THREE.Mesh(g, new THREE.RawShaderMaterial({ glslVersion: THREE.GLSL3, transparent: true, depthWrite: false, side: THREE.DoubleSide, polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -8, uniforms: shared,
    vertexShader: `precision highp float; in vec3 position; in vec4 at; uniform mat4 projectionMatrix,viewMatrix; out vec4 vA; void main(){ vA=at; gl_Position=projectionMatrix*viewMatrix*vec4(position,1.); }`,
    fragmentShader: `precision highp float; in vec4 vA; uniform sampler2D tFoam; uniform vec3 uAmb,uSunCol; uniform float uSunI; out vec4 o; void main(){ float e=1.-abs(vA.x); float L=texture(tFoam,vec2(vA.y,vA.x*.45)/1.7).r*.6+texture(tFoam,vec2(vA.y,vA.x*.5)/.6).r*.4; float a=smoothstep(1.02-vA.z*.95,1.50-vA.z*.85,L*.95+e*.34)*smoothstep(0.,.6,e)*min(1.,vA.z*1.5)*.72; o=vec4(vec3(.90,.95,.96)*(uAmb*.95+uSunCol*uSunI*.2)*a,a*.95); }`,
    blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor })); mesh.frustumCulled = false; mesh.renderOrder = 2;
  const find = (x, lab, xb) => { let a = M.IC - 10, b = M.NU - 40; for (let i = 0; i < 15; i++) { const m = (a + b) / 2; surf(x, m, xb, o); if (o.label < lab) a = m; else b = m; } return surf(x, uAt = (a + b) / 2, xb, o); };
  mesh.update = (trail, sea, x0) => { const n = trail.length; for (let i = 0; i < NT; i++) { const q = trail[Math.max(0, n - NT + i)] , k = i * 6, j = i * 8; if (!q || i < NT - n) { for (let c = 0; c < 6; c++) pos[k + c] = pos[k + c] * 0 - 999; for (let c = 0; c < 8; c++) at[j + c] = 0; continue; } const age = sea.t - q.t, w = q.w * (.45 + .55 * Math.min(1, age * 4)) + age * .13, lab = q.b - C * sea.t; const r = find(q.x, lab, sea.xb); const u = lab < r.label - .6 ? 0 : 1; p0.set(q.x - x0, r.y, r.z); const y0 = r.y, z0 = r.z; surf(q.x, uAt + 2, sea.xb, o); let ty = o.y - y0, tz = o.z - z0; const l = Math.hypot(ty, tz) || 1; ty /= l; tz /= l; const ny = tz, nz = -ty; const a = q.a * Math.pow(Math.max(0, 1 - age / 2.9), 1.2) * Math.min(1, age * 6) * u;
      pos[k] = p0.x; pos[k + 1] = p0.y - ty * w + ny * .03; pos[k + 2] = p0.z - tz * w + nz * .03; pos[k + 3] = p0.x; pos[k + 4] = p0.y + ty * w + ny * .03; pos[k + 5] = p0.z + tz * w + nz * .03; at[j] = -1; at[j + 1] = q.x; at[j + 2] = a; at[j + 4] = 1; at[j + 5] = q.x; at[j + 6] = a; }
    // collapse unused strip points onto the first live one
    const f = Math.max(0, NT - n); if (f < NT) for (let i = 0; i < f; i++) for (let c = 0; c < 6; c++) pos[i * 6 + c] = pos[f * 6 + c]; mesh.visible = n > 2; g.attributes.position.needsUpdate = g.attributes.at.needsUpdate = true; };
  return mesh;
}
