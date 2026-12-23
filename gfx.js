// Renderer, shared uniforms, HDR target, glow and film finish.
import * as THREE from './three.module.min.js';
import { FS_VERT, SKIES, makeSky, skyDome, v3 } from './sky.js';
import { waterMaterial, NCAP } from './water.js';
import { waveGeometry } from './wave.js';
import { Spray } from './spray.js';
const tri = () => new THREE.BufferGeometry().setAttribute('position', new THREE.BufferAttribute(new Float32Array([-1, -1, 0, 3, -1, 0, -1, 3, 0]), 3));
const V4 = n => Array.from({ length: n }, () => new THREE.Vector4());

export async function createGfx(canvas, opt = {}) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance', preserveDrawingBuffer: !!opt.preserve }); renderer.autoClear = false; renderer.outputColorSpace = THREE.LinearSRGBColorSpace;
  const loadTex = (f, wrap) => new Promise((ok, no) => new THREE.TextureLoader().load(new URL(f, import.meta.url).href, t => { t.wrapS = t.wrapT = wrap ? THREE.RepeatWrapping : THREE.ClampToEdgeWrapping; t.colorSpace = THREE.NoColorSpace; t.anisotropy = Math.min(8, renderer.capabilities.getMaxAnisotropy()); t.flipY = false; ok(t); }, undefined, no));
  const [tWater, tFoam, tSpray] = await Promise.all([loadTex('water.webp', 1), loadTex('foam.webp', 1), loadTex('spray.webp', 0)]);
  const U = { uTime: { value: 0 }, uXb: { value: 0 }, uXe: { value: 1e9 }, uFade: { value: 0 }, uCt: { value: 0 }, uSnap: { value: 0 }, uCam: { value: new THREE.Vector3() }, uInvVP: { value: new THREE.Matrix4() }, tWater: { value: tWater }, tFoam: { value: tFoam }, tSpray: { value: tSpray }, tSky: { value: null },
    uSun: { value: new THREE.Vector3() }, uSunCol: { value: new THREE.Vector3() }, uSunI: { value: 1 }, uHaze: { value: new THREE.Vector3() }, uAmb: { value: new THREE.Vector3() }, uDeep: { value: new THREE.Vector3() }, uScat: { value: new THREE.Vector3() }, uAbs: { value: new THREE.Vector3() }, uTurq: { value: 1 }, uDet: { value: 1 },
    uCap: { value: V4(NCAP) }, uCapB: { value: V4(NCAP) }, uBody: { value: new THREE.Vector4(0, -999, 0, .01) } };
  const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(50, 1, .12, 7000);
  const dome = skyDome(U); scene.add(dome);
  const water = new THREE.Mesh(waveGeometry(opt.quality ?? 1), waterMaterial(U)); water.frustumCulled = false; scene.add(water);
  const spray = new Spray(opt.spray ?? 4200, U); scene.add(spray.mesh);

  const rtOpt = { type: THREE.HalfFloatType, minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter };
  let rt, blooms = [];
  const quad = new THREE.Mesh(tri()), qs = new THREE.Scene(); quad.frustumCulled = false; qs.add(quad); const qc = new THREE.Camera();
  const down = new THREE.RawShaderMaterial({ glslVersion: THREE.GLSL3, depthTest: false, depthWrite: false, uniforms: { t: { value: null }, px: { value: new THREE.Vector2() }, th: { value: 0 } }, vertexShader: FS_VERT,
    fragmentShader: `precision highp float; in vec2 vUv; out vec4 o; uniform sampler2D t; uniform vec2 px; uniform float th; void main(){ vec3 c=vec3(0.); for(int i=0;i<4;i++){ vec2 d=vec2(i&1,i>>1)*2.-1.; vec3 q=min(texture(t,vUv+d*px).rgb,vec3(24.)); if(th>0.){ float l=max(q.r,max(q.g,q.b)); q*=max(l-th,0.)/max(l,1e-4); } c+=q; } o=vec4(c*.25,1.); }` });
  const fin = new THREE.RawShaderMaterial({ glslVersion: THREE.GLSL3, depthTest: false, depthWrite: false, vertexShader: FS_VERT, uniforms: { t: { value: null }, b0: { value: null }, b1: { value: null }, b2: { value: null }, uTime: U.uTime, expo: { value: 1 }, wet: { value: 0 }, asp: { value: 1 }, fade: { value: 0 }, flow: { value: 0 }, vig: { value: .42 } },
    fragmentShader: /* glsl */`precision highp float; in vec2 vUv; out vec4 o; uniform sampler2D t,b0,b1,b2; uniform float uTime,expo,wet,asp,fade,flow,vig;
    vec3 h32(vec2 p){ vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973)); q+=dot(q,q.yxz+33.33); return fract((q.xxy+q.yzz)*q.zyx); }
    vec2 drops(vec2 uv){ vec2 r=vec2(0.); for(int k=0;k<2;k++){ float sc=k==0?7.:15.; vec2 g=uv*sc; g.y+=flow*(k==0?.35:.12); vec2 id=floor(g); vec3 h=h32(id+float(k)*17.); vec2 c=g-id-.5-(h.xy-.5)*.55; c.y*=k==0?.75:1.; float rad=.05+.15*h.z*h.z*h.z; float on=step(1.-wet*.75,fract(h.z*7.13+h.x)); float d=length(c); r+=on*c/rad*smoothstep(rad,rad*.55,d)*smoothstep(0.,.25,wet)*.06; } return r; }
    vec3 aces(vec3 x){ return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.); }
    void main(){ vec2 uv=vUv; vec2 dr=wet>.01?drops(uv*vec2(asp,1.)):vec2(0.); uv-=dr; vec3 c=texture(t,uv).rgb; vec3 b=texture(b0,uv).rgb*.45+texture(b1,uv).rgb*.33+texture(b2,uv).rgb*.22; if(dot(dr,dr)>0.) c=mix(c,b/.9+c*.4,.15); c=c+b*.10;
      c*=expo; float v=length((vUv-.5)*vec2(1.,.85)); c*=1.-vig*smoothstep(.35,.95,v); c=aces(c*.80); c=pow(c,vec3(1./2.2)); float l=dot(c,vec3(.3,.59,.11)); c=mix(vec3(l),c,.98); c+=(h32(gl_FragCoord.xy+fract(uTime)*61.).x-.5)*.009; o=vec4(mix(c,vec3(.93,.97,.98),fade),1.); }` });
  let W = 1, H = 1;
  function resize(w, h, pr) {
    renderer.setPixelRatio(1); W = Math.max(2, Math.round(w * pr)); H = Math.max(2, Math.round(h * pr)); renderer.setSize(W, H, false); rt?.dispose(); blooms.forEach(b => b.dispose());
    rt = new THREE.WebGLRenderTarget(W, H, { ...rtOpt, samples: opt.msaa ?? 4, depthBuffer: true }); blooms = [4, 12, 36].map(k => new THREE.WebGLRenderTarget(Math.max(2, W / k | 0), Math.max(2, H / k | 0), { ...rtOpt, depthBuffer: false })); camera.aspect = w / h; fin.uniforms.asp.value = w / h; camera.updateProjectionMatrix();
  }
  const g = { opt, renderer, scene, camera, U, spray, water, dome, fin: fin.uniforms, resize, sky: null, skyName: '',
    setSky(k) { const P = SKIES[k]; g.sky?.dispose(); g.sky = makeSky(renderer, P, opt.skyW ?? 4096); g.skyName = k; U.tSky.value = g.sky.texture; U.uSun.value.copy(v3(P.sun)).normalize(); U.uSunCol.value.set(...P.sunCol); U.uSunI.value = P.sunI; U.uHaze.value.set(...P.haze); U.uDeep.value.set(...P.deep); U.uScat.value.set(...P.scat); U.uAbs.value.set(...P.absorb); const m = (i) => (P.zen[i] * .45 + P.hor[i] * .45 + P.cloudCol[i] * P.cloud * .18); U.uAmb.value.set(m(0), m(1), m(2)).multiplyScalar(.98); fin.uniforms.expo.value = P.expo; g.setTone(g.tone); },
    // The size of the waves sets the mood of the sea: deeper and darker as they grow, paler and clearer as they shrink. z: size, 1 is a 3.9 m face
    tone: 1, setTone(z) { g.tone = z; const P = SKIES[g.skyName]; if (!P) return; const l = Math.log2(z), t = (a, b, x) => { x = Math.min(1, Math.max(0, (x - a) / (b - a))); return x * x * (3 - 2 * x); }, dark = t(0, 3.3, l), pale = t(0, -1.95, l), f = (c, d, p) => c.map((v, i) => v * (1 + (d[i] - 1) * dark) * (1 + (p[i] - 1) * pale));
      U.uDeep.value.set(...f(P.deep, [.50, .55, .74], [1.3, 1.5, 1.4])); U.uScat.value.set(...f(P.scat, [.47, .55, .70], [1.25, 1.42, 1.30])); U.uAbs.value.set(...f(P.absorb, [1.25, 1.35, 1.2], [.75, .7, .75])); U.uDet.value = z > 1 ? Math.pow(z, .55) : Math.pow(z, .6); fin.uniforms.expo.value = P.expo * (1 - .13 * dark + .05 * pale); fin.uniforms.vig.value = .42 + .22 * dark; },
    render() {
      camera.updateMatrixWorld(); U.uCam.value.setFromMatrixPosition(camera.matrixWorld); U.uInvVP.value.copy(camera.projectionMatrix).multiply(camera.matrixWorldInverse).invert();
      renderer.setRenderTarget(rt); renderer.clear(); renderer.render(scene, camera);
      quad.material = down; let src = rt; down.uniforms.th.value = 1.05; for (const b of blooms) { down.uniforms.t.value = src.texture; down.uniforms.px.value.set(.8 / src.width, .8 / src.height); renderer.setRenderTarget(b); renderer.render(qs, qc); src = b; down.uniforms.th.value = 0; }
      quad.material = fin; fin.uniforms.t.value = rt.texture; fin.uniforms.b0.value = blooms[0].texture; fin.uniforms.b1.value = blooms[1].texture; fin.uniforms.b2.value = blooms[2].texture; renderer.setRenderTarget(null); renderer.render(qs, qc);
    } };
  return g;
}
