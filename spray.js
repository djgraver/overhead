// Spray, mist and splash: thousands of soft droplet clouds, stepped on the CPU and lit like the foam.
import * as THREE from './three.module.min.js';
export class Spray {
  constructor(max, shared) {
    this.max = max; this.n = 0; this.head = 0;
    this.p = new Float32Array(max * 3); this.v = new Float32Array(max * 3); this.a = new Float32Array(max * 4); // age, life, size0, size1
    this.b = new Float32Array(max * 4); // alpha, rot, drag, kind
    this.g = new Float32Array(max); this.alive = new Uint8Array(max); this.k = new Uint8Array(max);
    const g = new THREE.InstancedBufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(new Float32Array([-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0]), 3)); g.setIndex([0, 1, 2, 0, 2, 3]);
    this.i0 = new THREE.InstancedBufferAttribute(new Float32Array(max * 4), 4).setUsage(THREE.DynamicDrawUsage); this.i1 = new THREE.InstancedBufferAttribute(new Float32Array(max * 4), 4).setUsage(THREE.DynamicDrawUsage); this.i2 = new THREE.InstancedBufferAttribute(new Float32Array(max * 3), 3).setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('i0', this.i0); g.setAttribute('i1', this.i1); g.setAttribute('i2', this.i2); g.instanceCount = 0;
    this.mesh = new THREE.Mesh(g, new THREE.RawShaderMaterial({ glslVersion: THREE.GLSL3, transparent: true, depthWrite: false, uniforms: shared, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor,
      vertexShader: /* glsl */`precision highp float; in vec3 position; in vec4 i0,i1; in vec3 i2; uniform mat4 projectionMatrix,viewMatrix; uniform vec3 uCam; out vec2 vUv; out vec3 vL; out float vA; out vec3 vW;
        void main(){ vec4 c=viewMatrix*vec4(i0.xyz,1.); vec3 vv=mat3(viewMatrix)*i2; float sp=length(vv.xy); vec2 ax=sp>.01?vv.xy/sp:vec2(0.,1.); float st=1.+min(sp*.055,1.1)*i1.w; float ca=cos(i1.y),sa=sin(i1.y);
          vec2 q=vec2(ca*position.x-sa*position.y,sa*position.x+ca*position.y); vec2 along=ax*dot(q,ax); q=(q-along)/sqrt(st)+along*st; c.xy+=q*i0.w; gl_Position=projectionMatrix*c; vec4 fr=projectionMatrix*vec4(c.xy,min(c.z+i0.w*.9,-.12),1.); gl_Position.z=fr.z/fr.w*gl_Position.w; // sits just in front of the water it came from
          vec2 cell=vec2(mod(i1.z,2.),floor(i1.z*.5)); vUv=(position.xy*.5+.5+cell)*.5; vL=position; vA=i1.x*smoothstep(.25+i0.w*.6,1.5+i0.w*2.6,-c.z); vW=i0.xyz; }`,
      fragmentShader: /* glsl */`precision highp float; in vec2 vUv; in vec3 vL,vW; in float vA; uniform sampler2D tSpray; uniform vec3 uSun,uSunCol,uAmb,uCam,uHaze; uniform float uSunI; uniform mat4 viewMatrix; out vec4 o;
        void main(){ float t=texture(tSpray,vUv).r; float a=clamp(t*vA*1.25,0.,1.); if(a<.004) discard; vec3 V=normalize(vW-uCam); float fw=pow(max(dot(V,uSun),0.),6.);
          vec3 sv=mat3(viewMatrix)*uSun; float sh=.78+.28*dot(vL.xy,normalize(sv.xy+1e-4)); vec3 c=vec3(.95,.97,.98)*(uAmb*1.05+uSunCol*uSunI*(.27+.5*fw))*sh; float d=length(vW-uCam); c=mix(c,uHaze,1.-exp(-pow(d*.00105,1.25))); o=vec4(c*a,a); }` }));
    this.mesh.frustumCulled = false; this.mesh.renderOrder = 5;
  }
  emit(x, y, z, vx, vy, vz, life, s0, s1, alpha, drag = .6, grav = 9.8, stretch = 1, crisp = 0) {
    const i = this.head; this.head = (this.head + 1) % this.max; const k = i * 3, q = i * 4;
    this.p[k] = x; this.p[k + 1] = y; this.p[k + 2] = z; this.v[k] = vx; this.v[k + 1] = vy; this.v[k + 2] = vz; this.a[q] = 0; this.a[q + 1] = life; this.a[q + 2] = s0; this.a[q + 3] = s1;
    this.b[q] = alpha; this.b[q + 1] = Math.random() * 6.283; this.b[q + 2] = drag; this.b[q + 3] = stretch; this.g[i] = grav; this.k[i] = (Math.random() * 2 | 0) + (crisp ? 2 : 0); this.alive[i] = 1;
  }
  // wind: offshore, in the wave frame air rushes toward -z
  step(dt, wind, floor) {
    const { p, v, a, b, g, alive } = this;
    for (let i = 0; i < this.max; i++) if (alive[i]) {
      const k = i * 3, q = i * 4; if ((a[q] += dt) > a[q + 1]) { alive[i] = 0; continue; }
      const d = Math.min(1, b[q + 2] * dt); v[k] += (wind[0] - v[k]) * d; v[k + 1] += (wind[1] - v[k + 1]) * d - g[i] * dt; v[k + 2] += (wind[2] - v[k + 2]) * d;
      p[k] += v[k] * dt; p[k + 1] += v[k + 1] * dt; p[k + 2] += v[k + 2] * dt; if (p[k + 1] < floor) { alive[i] = 0; }
    }
  }
  upload(cam, x0) {
    const { p, a, b, alive, v } = this, A = this.i0.array, B = this.i1.array, V = this.i2.array; let n = 0;
    const order = this.order || (this.order = []); order.length = 0;
    for (let i = 0; i < this.max; i++) if (alive[i]) { const k = i * 3; order.push([i, (p[k] - x0 - cam.x) ** 2 + (p[k + 1] - cam.y) ** 2 + (p[k + 2] - cam.z) ** 2]); }
    order.sort((x, y) => y[1] - x[1]);
    for (const [i] of order) { const k = i * 3, q = i * 4, t = a[q] / a[q + 1], w = n * 4; A[w] = p[k] - x0; A[w + 1] = p[k + 1]; A[w + 2] = p[k + 2]; A[w + 3] = a[q + 2] + (a[q + 3] - a[q + 2]) * Math.sqrt(t);
      B[w] = b[q] * Math.min(1, t * 9) * Math.pow(1 - t, 1.3); B[w + 1] = b[q + 1]; B[w + 2] = this.k[i]; B[w + 3] = b[q + 3]; V[n * 3] = v[k]; V[n * 3 + 1] = v[k + 1]; V[n * 3 + 2] = v[k + 2]; n++; }
    this.mesh.geometry.instanceCount = n; for (const at of [this.i0, this.i1, this.i2]) { at.clearUpdateRanges(); at.addUpdateRange(0, n * at.itemSize); at.needsUpdate = true; } this.n = n;
  }
}
