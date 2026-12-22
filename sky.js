// Sky, clouds, sun and the coastline, painted once into a panorama that also lights the water.
import * as THREE from './three.module.min.js';

export const SKIES = {
  morning: { name: 'Clean morning', sun: [.62, .60, .52], sunCol: [1.0, .93, .82], sunI: 3.3, zen: [.10, .27, .56], hor: [.60, .75, .86], haze: [.66, .78, .86], cloud: .50, cloudCol: [1.0, .98, .95],
    deep: [.003, .029, .040], scat: [.014, .112, .108], absorb: [.70, .15, .20], land: [.20, .26, .22], expo: 1.0 },
  overcast: { name: 'Grey offshore', sun: [.35, .75, .55], sunCol: [1.0, .97, .93], sunI: 1.25, zen: [.42, .49, .58], hor: [.70, .75, .81], haze: [.70, .75, .81], cloud: .85, cloudCol: [.80, .83, .88],
    deep: [.003, .040, .036], scat: [.013, .122, .092], absorb: [.70, .15, .23], land: [.25, .30, .33], expo: 1.12 },
  evening: { name: 'Golden hour', sun: [.75, .20, -.62], sunCol: [1.0, .62, .30], sunI: 3.6, zen: [.16, .24, .44], hor: [.95, .66, .42], haze: [.90, .66, .47], cloud: .55, cloudCol: [1.0, .76, .56],
    deep: [.012, .046, .056], scat: [.058, .160, .130], absorb: [.56, .22, .30], land: [.15, .13, .15], expo: 1.0 },
};
export const v3 = a => new THREE.Vector3(...a);
export const FS_VERT = /* glsl */`in vec3 position; out vec2 vUv; void main(){ vUv=position.xy*.5+.5; gl_Position=vec4(position.xy,0.,1.); }`;
export const NOISE = /* glsl */`
float h21(vec2 p){ vec3 q=fract(vec3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float vn(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x),f.y); }
float fbm(vec2 p){ float a=.5,s=0.; for(int i=0;i<6;i++){ s+=a*vn(p); p=mat2(1.6,1.2,-1.2,1.6)*p+3.1; a*=.5; } return s; }
`;
const SKY_FRAG = /* glsl */`precision highp float; in vec2 vUv; out vec4 o;
uniform vec3 sun,sunCol,zen,hor,haze,cloudCol,land; uniform float sunI,cloud;
${NOISE}
void main(){
  float th=(vUv.x-.5)*6.2831853, ph=(vUv.y-.5)*3.14159265; vec3 d=vec3(cos(ph)*cos(th),sin(ph),cos(ph)*sin(th));
  float y=max(d.y,0.); float sd=max(dot(d,sun),0.);
  vec3 c=mix(hor,zen,1.-exp(-y*3.2)); c=mix(c,haze,exp(-y*14.)*.8);
  c+=sunCol*(.10*pow(sd,4.)+.22*pow(sd,24.)+.5*pow(sd,220.))*sunI*.42;
  if(d.y>0.005){
    // two cloud decks: high streaky cirrus and low broken cumulus, both flattening toward the horizon
    vec2 q=d.xz/(d.y+.09); 
    float ci=fbm(q*vec2(.55,1.9)+vec2(4.,9.)+fbm(q*.8)*1.2); ci=smoothstep(.50,.95,ci)*.55*cloud;
    float cu=fbm(q*1.25+11.3), cu2=fbm((q+sun.xz*.10)*1.25+11.3); float edge=mix(.62,.40,cloud); float m=smoothstep(edge,edge+.22,cu);
    float lit=clamp(.62+(cu-cu2)*2.6,0.,1.3); vec3 cc=mix(mix(zen,haze,.6)*.92,cloudCol*(1.0+.35*sunI*.2),lit)+sunCol*pow(sd,8.)*.5*(1.-m*.6);
    float fade=smoothstep(.015,.16,d.y);
    c=mix(c,cloudCol*1.05+sunCol*pow(sd,6.)*.3,ci*fade); c=mix(c,cc,m*fade*(.55+.45*cloud));
  }
  // headland and hills: far down the line and along the beach
  float az=atan(d.z,d.x); 
  { float e=d.y; float w1=smoothstep(-.30,.0,az)*smoothstep(3.3,1.4,az), n=fbm(vec2(az*4.,1.7)), n2=fbm(vec2(az*22.,7.));
    float h2=(.022+.075*n*n+.006*n2)*w1; float near=smoothstep(.05,.42,az)*smoothstep(3.1,1.2,az); float h1=(.004+.042*fbm(vec2(az*7.+9.,3.))+.009*n2)*near;
    vec2 tp=vec2(az*60.,e*240.); float tx=fbm(tp*.6), rid=fbm(vec2(az*26.+e*70.,e*30.));
    vec3 l2=mix(land*.75*(.75+.6*rid),haze,.66); vec3 l1=mix(land*(.45+.9*tx)*(.8+.7*max(sun.y,.2)),haze,.30);
    float px=.0016; c=mix(c,l2,smoothstep(px,-px,e-h2)*step(.001,h2)); c=mix(c,l1,smoothstep(px,-px,e-h1)*step(.001,h1));
    float beach=smoothstep(.0045,.0025,e)*smoothstep(.12,.5,az)*smoothstep(3.1,2.6,az); c=mix(c,mix(vec3(.80,.72,.58),haze,.25)*(.6+.5*sun.y),beach*step(e,.0045)); }
  if(d.y<0.) c=mix(haze*.92,vec3(.05,.16,.17),smoothstep(0.,-.25,d.y));
  o=vec4(c,1.); }`;
export function makeSky(renderer, P, w = 4096) {
  const rt = new THREE.WebGLRenderTarget(w, w / 2, { type: THREE.HalfFloatType, generateMipmaps: true, minFilter: THREE.LinearMipmapLinearFilter, magFilter: THREE.LinearFilter, depthBuffer: false });
  rt.texture.wrapS = THREE.RepeatWrapping; rt.texture.anisotropy = 4;
  const u = {}; for (const k of ['sunCol', 'zen', 'hor', 'haze', 'cloudCol', 'land']) u[k] = { value: v3(P[k]) };
  u.sun = { value: v3(P.sun).normalize() }; u.sunI = { value: P.sunI }; u.cloud = { value: P.cloud };
  const m = new THREE.Mesh(new THREE.BufferGeometry().setAttribute('position', new THREE.BufferAttribute(new Float32Array([-1, -1, 0, 3, -1, 0, -1, 3, 0]), 3)), new THREE.RawShaderMaterial({ glslVersion: THREE.GLSL3, vertexShader: FS_VERT, fragmentShader: SKY_FRAG, uniforms: u, depthTest: false, depthWrite: false }));
  m.frustumCulled = false; const s = new THREE.Scene(); s.add(m); const old = renderer.getRenderTarget(); renderer.setRenderTarget(rt); renderer.render(s, new THREE.Camera()); renderer.setRenderTarget(old); m.geometry.dispose(); m.material.dispose(); return rt;
}
export const GLSL_SKY = /* glsl */`
uniform sampler2D tSky; uniform vec3 uSun,uSunCol,uHaze; uniform float uSunI;
vec3 skyAt(vec3 d,float lod){ vec2 uv=vec2(atan(d.z,d.x)/6.2831853+.5,asin(clamp(d.y,-1.,1.))/3.14159265+.5); return textureLod(tSky,uv,lod).rgb; }
`;
export function skyDome(shared) {
  const m = new THREE.Mesh(new THREE.BufferGeometry().setAttribute('position', new THREE.BufferAttribute(new Float32Array([-1, -1, 0, 3, -1, 0, -1, 3, 0]), 3)), new THREE.RawShaderMaterial({ glslVersion: THREE.GLSL3, depthWrite: false, depthTest: false, uniforms: shared,
    vertexShader: /* glsl */`in vec3 position; uniform mat4 uInvVP; out vec4 vF; void main(){ gl_Position=vec4(position.xy,.99999,1.); vF=uInvVP*vec4(position.xy,1.,1.); }`,
    fragmentShader: /* glsl */`precision highp float; in vec4 vF; uniform vec3 uCam; out vec4 o; ${GLSL_SKY} void main(){ vec3 d=normalize(vF.xyz/vF.w-uCam); vec3 c=skyAt(d,0.); float s=max(dot(d,uSun),0.); c+=uSunCol*uSunI*(smoothstep(.99993,.99997,s)*14.+.9*pow(s,1800.)); o=vec4(c,1.); }` }));
  m.frustumCulled = false; m.renderOrder = -10; return m;
}
