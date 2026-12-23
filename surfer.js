// The rider: a skinned human body posed by inverse kinematics on a shortboard.
import * as THREE from './three.module.min.js';
import D from './surfer-data.js';
import { NCAP } from './water.js';
const V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z), Q = () => new THREE.Quaternion();
const raw = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
const B = {}; D.bones.forEach((b, i) => B[b[0]] = i); const NB = D.bones.length, REST = D.bones.map(b => V(...b[2])), PAR = D.bones.map(b => b[1]);

const LIT = /* glsl */`
uniform vec3 uSun,uSunCol,uAmb,uScat,uCam,uHaze; uniform float uSunI,uShade,uTube; uniform sampler2D tSky;
vec3 skyL(vec3 d,float l){ return textureLod(tSky,vec2(atan(d.z,d.x)/6.2831853+.5,asin(clamp(d.y,-1.,1.))/3.14159265+.5),l).rgb; }
vec3 light(vec3 alb,vec3 N,vec3 P,float gloss,float ao){ vec3 V=normalize(uCam-P); float nl=dot(N,uSun); float s=1.-uShade;
  vec3 amb=mix(uScat*1.9+uAmb*.10,uAmb*1.05,N.y*.5+.5); amb=mix(amb,uAmb*vec3(.42,.62,.60),uTube*.6);
  vec3 c=alb*(amb*ao+uSunCol*uSunI*.34*clamp((nl+.12)/1.12,0.,1.)*s);
  vec3 R=reflect(-V,N); float nv=dot(N,V), f=.028+.6*pow(1.-max(nv,0.),5.)*smoothstep(-.2,.15,nv)*mix(.35,1.,smoothstep(.1,.6,gloss)); vec3 env=skyL(normalize(vec3(R.x,abs(R.y)+.02,R.z)),mix(6.5,4.,gloss))*mix(.25,1.,smoothstep(-.3,.4,R.y)); env=mix(env,uAmb*.4,uTube*.6);
  c+=env*f*gloss*ao; vec3 H=normalize(V+uSun); c+=uSunCol*uSunI*pow(max(dot(N,H),0.),mix(10.,90.,gloss))*gloss*.55*max(nl,0.)*s; return c; }
`;
export function makeRider(shared) {
  const g = new THREE.BufferGeometry(), q = new Uint16Array(raw(D.pos).buffer), n = D.n, pos = new Float32Array(n * 3);
  for (let i = 0; i < n * 3; i++) pos[i] = D.lo[i % 3] + (D.hi[i % 3] - D.lo[i % 3]) * q[i] / 65535;
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.BufferAttribute(new Uint16Array(raw(D.uv).buffer), 2, true));
  { const bi = new THREE.InterleavedBuffer(raw(D.si), 8), bw = new THREE.InterleavedBuffer(raw(D.sw), 8); for (const [k, b, u] of [['si', bi, false], ['sw', bw, true]]) { g.setAttribute(k, new THREE.InterleavedBufferAttribute(b, 4, 0, u)); g.setAttribute(k + '2', new THREE.InterleavedBufferAttribute(b, 4, 4, u)); } } const mat = raw(D.mat); g.setAttribute('mt', new THREE.BufferAttribute(Float32Array.from(mat), 1)); g.setIndex(new THREE.BufferAttribute(new Uint16Array(raw(D.idx).buffer), 1));
  // smooth normals across texture seams
  { const map = new Map(), N = new Float32Array(n * 3), id = new Int32Array(n); for (let i = 0; i < n; i++) { const k = q[i * 3] + ',' + q[i * 3 + 1] + ',' + q[i * 3 + 2]; if (!map.has(k)) map.set(k, i); id[i] = map.get(k); }
    const I = g.index.array, a = V(), b = V(), c = V(); for (let i = 0; i < I.length; i += 3) { const [x, y, z] = [id[I[i]], id[I[i + 1]], id[I[i + 2]]]; a.fromArray(pos, x * 3); b.fromArray(pos, y * 3).sub(a); c.fromArray(pos, z * 3).sub(a); b.cross(c); for (const k of [x, y, z]) { N[k * 3] += b.x; N[k * 3 + 1] += b.y; N[k * 3 + 2] += b.z; } }
    for (let i = 0; i < n; i++) { const k = id[i] * 3; a.set(N[k], N[k + 1], N[k + 2]).normalize(); if (i !== id[i]) { N[i * 3] = a.x; N[i * 3 + 1] = a.y; N[i * 3 + 2] = a.z; } } for (let i = 0; i < n; i++) { a.fromArray(N, i * 3).normalize().toArray(N, i * 3); } g.setAttribute('normal', new THREE.BufferAttribute(N, 3)); }
  const bones = Array.from({ length: NB * 3 }, () => new THREE.Vector4());
  const own = { uBones: { value: bones }, tSkin: { value: null }, tHair: { value: null }, tEye: { value: null }, uShade: { value: 0 }, uTube: { value: 0 }, uEyes: { value: 0 }, uVest: { value: 0 }, uAccent: { value: V(.85, .20, .05) } };
  const L = (k, f) => new THREE.TextureLoader().load(new URL(f, import.meta.url).href, t => { t.flipY = false; t.colorSpace = THREE.NoColorSpace; t.anisotropy = 4; own[k].value = t; });
  const U = { ...shared, ...own }; L('tSkin', 'skin.webp'); L('tHair', 'hair.webp'); L('tEye', 'eyes.webp');
  const body = new THREE.Mesh(g, new THREE.RawShaderMaterial({ glslVersion: THREE.GLSL3, side: THREE.DoubleSide, alphaToCoverage: true, uniforms: U,
    vertexShader: /* glsl */`precision highp float; uniform float uEyes; in vec3 position,normal; in vec2 uv; in vec4 si,sw,si2,sw2; in float mt; uniform mat4 projectionMatrix,viewMatrix; uniform vec4 uBones[${NB * 3}]; out vec3 vP,vN,vR,vRn; out vec2 vUv; flat out float vM;
      void main(){ vec4 a=vec4(0.),b=vec4(0.),c=vec4(0.); for(int i=0;i<4;i++){ int k=int(si[i]+.5)*3; a+=uBones[k]*sw[i]; b+=uBones[k+1]*sw[i]; c+=uBones[k+2]*sw[i]; k=int(si2[i]+.5)*3; a+=uBones[k]*sw2[i]; b+=uBones[k+1]*sw2[i]; c+=uBones[k+2]*sw2[i]; } vec4 p=vec4(position,1.); vP=vec3(dot(a,p),dot(b,p),dot(c,p)); vN=vec3(dot(a.xyz,normal),dot(b.xyz,normal),dot(c.xyz,normal)); vR=position; vRn=normal; vUv=uv; vM=mt; gl_Position=projectionMatrix*viewMatrix*vec4(vP,1.); if(uEyes>.5&&position.y>1.44&&abs(position.x)<.2) gl_Position=vec4(0.,0.,-9.,1.); }`,
    fragmentShader: /* glsl */`precision highp float; in vec3 vP,vN,vR,vRn; in vec2 vUv; flat in float vM; out vec4 o; uniform sampler2D tSkin,tHair,tEye; uniform vec3 uAccent; uniform float uVest; ${LIT}
      float edge(float a,float w){ return smoothstep(-w,w,a); }
      void main(){ vec2 uv=vec2(vUv.x,1.-vUv.y); vec3 N=normalize(vN); vec3 V=normalize(uCam-vP); if(dot(N,V)<0.&&vM>.5) N=-N; float ao=1.; vec3 c; 
        if(vM>1.5){ c=pow(texture(tEye,uv).rgb,vec3(2.2)); o=vec4(light(c,N,vP,.8,.75),1.); return; }
        if(vM>.5){ vec4 h=texture(tHair,uv); float ha=clamp((h.a-.35)/max(fwidth(h.a),.02)+.5,0.,1.); if(ha<.05) discard; c=pow(h.rgb,vec3(2.2))*vec3(.30,.22,.16)+.004; o=vec4(light(c,normalize(N+vec3(0,.3,0)),vP,.10+.22*smoothstep(.15,.5,h.g),.8),ha); return; }
        vec3 r=vR; float ax=abs(r.x);
        // where the wetsuit stops: neck, wrists, ankles
        float neck=edge(1.530-.024*cos(atan(r.x,r.z-.01))-r.y,.0025); vec3 hd=normalize(vec3(.7125,-.56,.42)); float wr=edge(.4350-dot(vec3(ax,r.y-1.147,r.z-.19)-vec3(.0,0.,0.),vec3(.62,-.55,.56))-.170,.0025); float an=edge(r.y-.125,.0025);
        float arm=step(.2,ax)*step(.9,r.y); float suit=neck*mix(1.,wr,arm)*an;
        vec3 sk=pow(texture(tSkin,uv).rgb,vec3(2.2)); sk*=vec3(.80,.66,.56);
        // eyebrows and a day of stubble
        { float t=(ax-.0150)/.0440, by=1.6925+.0085*sin(clamp(t*1.02,0.,1.1)*2.55)-.0055*t, th=mix(.0052,.0014,smoothstep(.2,1.,t)); float hr=.88+.12*sin(ax*5200.+r.y*3800.+sin(ax*900.)*3.); float br=smoothstep(th,th*.35,abs(r.y-by))*smoothstep(-.06,.10,t)*smoothstep(1.06,.92,t)*step(.09,r.z); sk*=1.-.80*br*hr;
          float bd=smoothstep(1.632,1.612,r.y+.10*max(0.,ax-.03))*smoothstep(1.545,1.575,r.y)*smoothstep(.055,.085,r.z); sk*=mix(vec3(1.),vec3(.78,.80,.84),bd); }
        float side=smoothstep(.115,.150,ax)*(1.-arm)*step(.95,r.y); float stripe=arm*smoothstep(.006,.004,abs(r.y-(1.372-.0*ax))-.020);
        float seam=min(abs(ax-.088-.02*sin(r.y*6.)),abs(r.y-1.01)); float knee=smoothstep(.075,.06,length(vec2(ax-.175,(r.y-.50)*.72)))*step(0.,r.z);
        vec3 su=mix(vec3(.0125,.0135,.016),vec3(.030,.034,.040),side); su=mix(su,uAccent*.62,stripe); su=mix(su,vec3(.024),knee); { float ve=uVest*(1.-arm)*smoothstep(1.005,1.015,r.y)*smoothstep(1.500,1.488,r.y)*smoothstep(.205,.195,ax); su=mix(su,uAccent*1.05*(1.-.5*smoothstep(.006,.003,min(ax,abs(r.y-1.20)))),ve); } // an impact vest on big days
         su*=1.-.5*smoothstep(.0035,.0015,seam)*step(.13,r.y);
        float logo=smoothstep(.0,.003,.020-length(vec2(r.x-.085,(r.y-1.345)*1.7)))*step(0.,r.z); su=mix(su,vec3(.7),logo*.8);
        c=mix(sk,su,suit); float cre=.5+.5*sin(r.y*95.+sin(r.x*40.)*2.); ao=mix(1.,.80+.2*cre,suit*.35); ao*=mix(1.,.72,smoothstep(.14,.05,ax)*step(.55,r.y)*step(r.y,.92));
        o=vec4(light(c,N,vP,mix(.28,.17,suit),ao),1.); }` }));
  body.frustumCulled = false;

  // ---- board: a 5'11 x 18 3/4 x 2 3/8 thruster with a squash tail, from the measurements a shaper would write down.
  // Every table runs from the tail to the nose: inches from the tail, then inches.
  const curve = tb => { const n = tb.length, d = tb.slice(1).map((p, i) => (p[1] - tb[i][1]) / (p[0] - tb[i][0])), g = tb.map((_, i) => !i ? d[0] : i === n - 1 ? d[n - 2] : d[i - 1] * d[i] <= 0 ? 0 : 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])); return x => { let i = 0; while (i < n - 2 && x > tb[i + 1][0]) i++; const h = tb[i + 1][0] - tb[i][0], t = Math.min(1, Math.max(0, (x - tb[i][0]) / h)), u = 1 - t; return tb[i][1] * u * u * (1 + 2 * t) + tb[i + 1][1] * t * t * (3 - 2 * t) + h * (g[i] * t * u * u - g[i + 1] * t * t * u); }; };
  const IN = .0254, LENi = 71, LEN = LENi * IN, Z0 = -.846; // Z0: where the tail sits behind the rider's middle
  const plan = curve([[0, 2.75], [1, 3.72], [3, 4.88], [6, 5.98], [12, 7.35], [18, 8.28], [24, 8.92], [30, 9.28], [37, 9.40], [43, 9.22], [48, 8.72], [53, 7.80], [59, 5.98], [63, 4.36], [66, 2.98], [68.5, 1.72], [70, .86], [71, .10]]);
  const rocker = curve([[0, 2.35], [6, 1.42], [12, .80], [20, .30], [32, 0], [41, .12], [48, .55], [54, 1.22], [60, 2.28], [66, 3.75], [71, 5.20]]), foil = curve([[0, .62], [3, 1.02], [8, 1.42], [14, 1.80], [24, 2.24], [35, 2.38], [46, 2.18], [54, 1.72], [60, 1.24], [66, .74], [71, .26]]);
  const bottomY = x => (rocker(x) - 2.38) * IN; // the deck under the rider's middle is height 0
  const bg = new THREE.BufferGeometry(), bp = [], bc = [], bi = [], NR = 32, stations = [0, .12, .35, .7, 1.2, 1.9, 2.8, 4]; for (let x = 5.5; x < 66; x += 1.75) stations.push(x); stations.push(66.6, 67.8, 68.8, 69.6, 70.2, 70.65, 71);
  const NLb = stations.length - 1; for (const x of stations) { const corner = x < 1.2 ? .80 + .20 * Math.sqrt(1 - Math.pow(1 - x / 1.2, 2)) : 1, w = plan(x) * IN * corner, T = foil(x) * IN * (x < .7 ? .55 + .45 * Math.sqrt(1 - Math.pow(1 - x / .7, 2)) : 1), y0 = bottomY(x);
    for (let j = 0; j <= NR; j++) { const a = j / NR * Math.PI * 2, c = Math.cos(a), s = Math.sin(a), deck = s >= 0; // domed deck, rails low and tucked under, a flat bottom with a little concave
      const fx = Math.sign(c) * Math.pow(Math.abs(c), deck ? .74 : .5), fy = deck ? .38 + .62 * Math.pow(s, 1.05) : .38 - .38 * Math.pow(-s, .5), hollow = deck ? 0 : .11 * IN * Math.max(0, 1 - fx * fx * 1.6) * Math.min(1, Math.max(0, (52 - x) / 14)) * Math.min(1, x / 10);
      const kick = deck ? .019 * Math.min(1, Math.max(0, (4.4 - x) / 2.6)) * Math.min(1, x / .7) * Math.pow(Math.max(0, 1 - Math.pow(Math.abs(fx), 3.5)), .7) : 0; bp.push(fx * w, y0 + fy * T + hollow + kick, Z0 + x * IN); bc.push(x / LENi, fx, deck ? 1 : 0); } }
  for (let i = 0; i < NLb; i++) for (let j = 0; j < NR; j++) { const a = i * (NR + 1) + j, b = a + 1, c = a + NR + 1, d = c + 1; bi.push(a, c, b, b, c, d); }
  for (const i of [0, NLb]) { const k = bp.length / 3, o = i * (NR + 1), x = stations[i]; bp.push(0, bottomY(x) + foil(x) * IN * .4, Z0 + x * IN); bc.push(x / LENi, 0, 0); for (let j = 0; j < NR; j++) i ? bi.push(o + j, k, o + j + 1) : bi.push(o + j, o + j + 1, k); } // close the ends
  // fins: raked back, thick in front, toed in and leaning out. x: from the stringer, back: inches from the tail to the rear edge
  const fin = (x, back, size, cant, toe) => { const N = 9, base = .111 * size, deep = .1155 * size, k = bp.length / 3; for (const sd of [-1, 1]) for (let i = 0; i <= N; i++) { const h = i / N, lead = (.111 - .070 * h - .070 * h * h * h) * size, rear = (-.010 * h - .028 * h * h) * size, mid = rear + (lead - rear) * .62, y = -deep * h; for (const [z, th] of [[lead, 0], [mid, .0032 * (1 - .8 * h)], [rear, 0]]) { const zz = z + back * IN, xi = zz / IN; bp.push(x + cant * deep * h + sd * th - toe * (z - base * .5), bottomY(Math.max(0, xi)) * (1 - h) + (bottomY(back + 2) + y) * h + .002 * (1 - h), Z0 + zz); bc.push(2, h, 0); } }
    for (const o of [0, 1]) for (let i = 0; i < N; i++) for (const q of [0, 1]) { const a = k + (o * (N + 1) + i) * 3 + q, b = a + 1, c = a + 3, d = c + 1; o ? bi.push(a, c, b, b, c, d) : bi.push(a, b, c, b, d, c); } };
  fin(.150, 11, 1, .10, .055); fin(-.150, 11, 1, -.10, -.055); fin(0, 3.4, .97, 0, 0);
  bg.setAttribute('position', new THREE.Float32BufferAttribute(bp, 3)); bg.setAttribute('bc', new THREE.Float32BufferAttribute(bc, 3)); bg.setIndex(bi); bg.computeVertexNormals();
  { const n = bg.attributes.normal; for (let i = 0; i <= NLb; i++) { const a = i * (NR + 1), b = a + NR, x = n.getX(a) + n.getX(b), y = n.getY(a) + n.getY(b), z = n.getZ(a) + n.getZ(b), l = Math.hypot(x, y, z); for (const k of [a, b]) n.setXYZ(k, x / l, y / l, z / l); } } // no seam along the rail
  const board = new THREE.Mesh(bg, new THREE.RawShaderMaterial({ glslVersion: THREE.GLSL3, side: THREE.DoubleSide, uniforms: U,
    vertexShader: `precision highp float; in vec3 position,normal,bc; uniform mat4 projectionMatrix,viewMatrix,modelMatrix; out vec3 vP,vN,vC,vR; void main(){ vec4 p=modelMatrix*vec4(position,1.); vP=p.xyz; vN=mat3(modelMatrix)*normal; vC=bc; vR=position; gl_Position=projectionMatrix*viewMatrix*p; }`,
    fragmentShader: /* glsl */`precision highp float; in vec3 vP,vN,vC,vR; uniform vec3 uAccent; out vec4 o; ${LIT}
      float edge(float d){ return smoothstep(.0022,-.0022,d); }
      void main(){ vec3 N=normalize(vN); if(dot(N,uCam-vP)<0.) N=-N; float X=vC.x*71., x=vR.x/.0254, ax=abs(x); vec3 c=vec3(.80,.80,.775); float gl=.8;
        if(vC.x>1.5){ c=mix(vec3(.026,.030,.036),uAccent*.5,smoothstep(.55,.62,vC.y)*.8); gl=.5; } else { float d=step(.5,vC.z);
          c*=1.-.42*smoothstep(.10,.04,ax); // stringer
          float lap=smoothstep(.055,.0,abs(abs(vC.y)-.86)); c*=1.-.05*lap*d;
          // colour: sprayed along the rails from the nose, running out to nothing beside the front foot
          float r=ax-mix(.8,9.7,1.-pow(clamp((X-34.)/33.,0.,1.),1.5)); r=max(r,X-69.2); c=mix(c,uAccent*.8,edge(-r*.0254)); c=mix(c,vec3(.03,.04,.05),d*edge((abs(r+.34)-.09)*.0254)*step(X,68.4));
          float m=length(vec2(x,(X-47.5)*.8)); c=mix(c,vec3(.03,.04,.05),d*edge((abs(m-1.55)-.16)*.0254)); c=mix(c,vec3(.03,.04,.05),d*edge((abs(x*.35+.45*sin(x*2.1)-(X-47.5)*.8)-.18)*.0254)*step(m,1.45));
          // tail pad in three pieces, cut to follow the outline
          float w=mix(3.6,6.3,smoothstep(1.,12.,X)), front=12.6-.045*x*x, pad=d*edge((ax-w)*.0254)*edge((X-front)*.0254)*edge((1.0-X)*.0254)*(1.-edge((abs(ax-1.75)-.13)*.0254)*step(4.6,X))*(1.-edge((abs(X-4.7)-.12)*.0254));
          vec2 gv=abs(fract(vec2(x+X,x-X)*1.6)-.5); float gr=.62+.38*smoothstep(.10,.22,min(gv.x,gv.y)); c=mix(c,vec3(.024,.026,.030)*gr,pad); gl=mix(gl,.12,pad);
          float wa=d*smoothstep(14.,17.,X)*smoothstep(50.,44.,X)*smoothstep(8.6,7.2,ax); float lump=.5+.5*sin(x*7.9+sin(X*5.6))*sin(X*8.7+sin(x*4.)); c*=1.-.09*wa*lump; gl=mix(gl,.3,wa); }
        o=vec4(light(c,N,vP,gl,1.),1.); }` })); board.frustumCulled = false;

  // ---- posing ---------------------------------------------------------------------
  // A pose is written the way a coach would say it. Lengths in metres over the board (f toward the nose, t toward
  // the toe side, u up), angles in degrees.
  //   hf ht hu  where the hips are            hy hp hr  hips turned to the nose, pitched, dropped to one side
  //   sp st sl  spine rounded, twisted to the nose, bent sideways
  //   fa fe fb  front arm: 0 = straight ahead of the chest, 90 = out to the side; -90 = hanging, 0 = level; elbow bend
  //   ra re rb  rear arm, the same            nf tf  feet      kt hl  rear knee tucked in, rear heel lifted
  //   gr gf     rear hand on the toe rail, front hand on the heel rail   fi  fists   prone  lying down
  const P0 = { hf: -.02, ht: -.05, hu: .72, hy: 42, hp: 9, hr: 0, sp: 27, st: 20, sl: 0, fa: 34, fe: -34, fb: 26, ra: 98, re: -22, rb: 60, nf: .30, tf: -.43, kt: .5, hl: 0, gr: 0, gf: 0, fi: 0, prone: 0 };
  const POSES = {
    trim: P0,
    crouch: { ...P0, hf: -.08, ht: -.12, hu: .44, hp: 24, sp: 50, st: 20, fa: 24, fe: -36, fb: 34, ra: 84, re: -4, rb: 26, kt: .62, hl: .35 },
    // folded up in the barrel, a hand on the outside rail and the back knee dropped in between the feet; the first is for a rider facing the wave, who trails the back hand in the wall and holds on with the front one
    grab: { ...P0, hf: -.15, ht: -.09, hu: .27, hy: 62, hp: 17, sp: 44, st: 40, sl: -14, fa: 30, fe: -70, fb: 16, ra: 92, re: 8, rb: 24, kt: .9, hl: .5, gf: 1 },
    grabBack: { ...P0, hf: -.12, ht: -.13, hu: .36, hy: 50, hp: 18, sp: 48, st: 26, sl: 6, fa: 78, fe: 4, fb: 24, ra: 30, re: -54, rb: 40, kt: .95, hl: .6, gr: 1 },
    toeLow: { ...P0, hf: .02, ht: .05, hu: .54, hy: 40, hp: 24, sp: 34, st: 30, sl: -12, fa: 46, fe: 30, fb: 24, ra: 74, re: -64, rb: 14, kt: .5, hl: .3 },
    heelLow: { ...P0, hf: -.02, ht: -.18, hu: .56, hy: 58, hp: 2, sp: 18, st: 38, sl: 8, fa: 70, fe: 22, fb: 24, ra: 34, re: -48, rb: 40, kt: .6 },
    heelTop: { ...P0, hf: -.14, ht: -.15, hu: .58, hy: 54, hp: 12, sp: 24, st: 50, sl: 12, fa: 84, fe: -18, fb: 20, ra: 50, re: 52, rb: 36, kt: .65 },
    toeTop: { ...P0, hf: -.14, ht: .03, hu: .57, hy: 14, hp: 26, sp: 38, st: -20, sl: -12, fa: 2, fe: -40, fb: 28, ra: 94, re: 46, rb: 24, kt: .5, hl: .25 },
    low: { ...P0, hf: .03, ht: -.08, hu: .52, hy: 36, hp: 18, sp: 38, st: 26, sl: 5, fa: 30, fe: -44, fb: 18, ra: 70, re: -58, rb: 20, kt: .62, hl: .3 }, // dropped into the legs, back hand trailing in the water
    tall: { ...P0, hf: -.08, ht: -.02, hu: .79, hy: 50, hp: 2, sp: 15, st: 6, sl: -4, fa: 62, fe: 4, fb: 36, ra: 96, re: 12, rb: 46, kt: .4 }, // up on straighter legs, arms wide
    fast: { ...P0, hf: .09, ht: -.05, hu: .56, hy: 30, hp: 22, sp: 40, st: 16, fa: 14, fe: -24, fb: 14, ra: 104, re: -30, rb: 34, kt: .55, hl: .25 }, // weight on the front foot, arms along the board
    stall: { ...P0, hf: -.27, ht: -.09, hu: .62, hy: 46, hp: -4, sp: 16, st: 20, fa: 46, fe: 16, fb: 30, ra: 92, re: -46, rb: 18, kt: .5 }, // sat back on the tail
    air: { ...P0, hf: -.04, ht: -.10, hu: .44, hy: 32, hp: 32, sp: 54, st: 14, fa: 58, fe: 46, fb: 36, ra: 60, re: -50, rb: 30, tf: -.36, kt: .7, gr: 1 },
    loose: { ...P0, hu: .74, hy: 20, hp: 20, sp: 28, st: 0, fa: 70, fe: 26, fb: 46, ra: 74, re: 18, rb: 52, kt: .4 },
    sink: { ...P0, hf: -.18, ht: -.06, hu: .60, hy: 34, hp: 16, sp: 20, st: 4, fa: 86, fe: 34, fb: 34, ra: 92, re: 40, rb: 32, kt: .4 }, // arms out, trying to stay on a board that has stopped
    prone: { ...P0, hf: -.12, ht: 0, hu: .13, hy: 0, hp: 0, sp: -30, st: 0, prone: 1 },
    push: { ...P0, hf: -.18, ht: 0, hu: .36, hy: 6, hp: 10, sp: 4, st: 0, nf: .02, tf: -.62, prone: .72 },
    claim: { ...P0, hu: .86, hp: 4, sp: 2, st: 14, fa: 44, fe: 66, fb: 52, ra: 52, re: 70, rb: 56, fi: 1 },
  };
  // how quickly each part of the body answers, and how much it swings past: hips lead, the back follows, arms trail
  const SPR = {}; for (const k in P0) SPR[k] = k[0] === 'h' ? [13, .9] : k[0] === 's' ? [10, .72] : /^[fr][aeb]$/.test(k) ? [7.5, .58] : [13, 1]; SPR.hu = [13, .74]; SPR.hf = SPR.ht = [11, .85]; SPR.gr = SPR.gf = [12, 1]; SPR.prone = [13, 1];
  const KEYS = Object.keys(P0), cur = { ...P0 }, vel = Object.fromEntries(KEYS.map(k => [k, 0])), D2R = Math.PI / 180, cl = (x, a, b) => x < a ? a : x > b ? b : x, mx = (a, b, t) => a + (b - a) * t, sm = (a, b, x) => { x = cl((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); };
  const R = Array.from({ length: NB }, Q), X = Array.from({ length: NB }, V); const e1 = new THREE.Euler(), q1 = Q(), q2 = Q(), q3 = Q(), m = new THREE.Matrix4();
  const v = Array.from({ length: 16 }, V);
  const childPos = i => X[i].copy(REST[i]).sub(REST[PAR[i]]).applyQuaternion(R[PAR[i]]).add(X[PAR[i]]);
  const basisQ = (d, p, out) => { const y = v[0].copy(d).normalize(), z = v[1].copy(p).addScaledVector(y, -p.dot(y)); if (z.lengthSq() < 1e-8) z.set(.3, .1, .9).addScaledVector(y, -z.dot(y)); z.normalize(); const x = v[2].crossVectors(y, z); m.makeBasis(x, y, z); return out.setFromRotationMatrix(m); };
  const limb = (a, b, c, target, pole, restPole, most) => { // two-bone reach; never quite straight, never folded shut
    const l1 = REST[b].distanceTo(REST[a]), l2 = REST[c].distanceTo(REST[b]); const d = v[3].copy(target).sub(X[a]); let L = d.length(); const dir = v[4].copy(d).multiplyScalar(1 / Math.max(L, 1e-5)); L = cl(L, Math.sqrt(l1 * l1 + l2 * l2 - 2 * l1 * l2 * .82), (l1 + l2) * most); const p = v[5].copy(pole).addScaledVector(dir, -pole.dot(dir)).normalize();
    const ca = (l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), sa = Math.sqrt(Math.max(0, 1 - ca * ca)); const k = v[6].copy(X[a]).addScaledVector(dir, l1 * ca).addScaledVector(p, l1 * sa);
    const set = (i, r0, r1, p0, p1) => { basisQ(v[7].copy(r1).sub(r0), restPole, q1); basisQ(v[8].copy(p1).sub(p0), p, q2); R[i].copy(q2).multiply(q1.invert()); };
    const end = v[9].copy(X[a]).addScaledVector(dir, L); set(a, REST[a], REST[b], X[a], k); X[b].copy(k); set(b, REST[b], REST[c], k, end); X[c].copy(end); };
  // each arm: which way its elbow points at rest, which way the palm faces, and where the hand is lagging
  const ARM = {}; for (const s of 'LR') { const a = REST[B['arm' + s]], b = REST[B['fore' + s]], c = REST[B['hand' + s]], d = V().copy(c).sub(a).normalize(), rp = V().copy(b).sub(a); rp.addScaledVector(d, -rp.dot(d)).normalize(); const fd = V().copy(REST[B['fing' + s]]).sub(c).normalize(), lat = V(...D.palm[s][1]).sub(V(...D.palm[s][0])).normalize(); lat.addScaledVector(fd, -lat.dot(fd)).normalize(); const palm = V().crossVectors(fd, lat).normalize(); if (palm.y > 0) palm.negate(); ARM[s] = { rp, fd, lat, palm, len1: a.distanceTo(b), len2: b.distanceTo(c), sd: s === 'L' ? 1 : -1, wet: V(), off: V(), offV: V(), last: V(), lastV: V(), acc: V(), loc: V(), knee: V(0, 0, 1), on: false, curl: V().crossVectors(fd, palm).normalize(), tw: 0 }; }
  const kneeRest = V(0, 0, 1), kneeX = V(1, 0, 0), Q3 = Q(); const facing = (d, up, out) => { const z = v[0].copy(d).normalize(), x = v[2].crossVectors(up, z).normalize(), y = v[1].crossVectors(z, x); m.makeBasis(x, y, z); return out.setFromRotationMatrix(m); };
  const st = { stance: -1, weights: { trim: 1 }, time: 0, paddle: 0, paddleOn: false, flail: 0, upright: 1, dt: 0, turn: 0, lead: 0, load: 1, pump: 0, side: 0, fore: 0, beat: 1, bump: 0, drive: 0, look: null, fresh: true };
  const F = V(), T = V(), Up = V(), Ub = V(), Tb = V(), O = V(), tmp = V(), tmp2 = V(), pole = V(), look = V(1, 0, 0), Cf = V(), Co = V(), Hf = V(), Ho = V(), Cu = V();
  const bs = (f, t, u, out) => out.copy(O).addScaledVector(F, f).addScaledVector(T, t).addScaledVector(Up, u), bb = (f, t, u, out) => out.copy(O).addScaledVector(F, f).addScaledVector(Tb, t).addScaledVector(Ub, u); // on the board, and in the rider's own more upright balance
  const wob = (a, b, c) => Math.sin(st.time * a + c) * .6 + Math.sin(st.time * b + c * 2.3 + 1) * .4;
  const pushOut = (p, a, b, r) => { const ab = v[10].copy(b).sub(a), t = cl(v[11].copy(p).sub(a).dot(ab) / ab.lengthSq(), 0, 1), q = v[12].copy(a).addScaledVector(ab, t), d = v[13].copy(p).sub(q), l = d.length(); if (l < r) p.addScaledVector(d, (r - l) / Math.max(l, .02)); };
  const rider = { body, board, own, st, POSES, X, B, R, ARM, REST, k: 1, // k: size of the body in wave units, small on a big wave
    pose(dt) {
      let sum = 0; for (const w in st.weights) sum += st.weights[w]; st.dt = dt; const live = 1 - cl(cur.prone * 1.4, 0, 1), add = rider.add;
      // The living part on top of the pose. pump: down (-1) and up (1) through the legs, over and over; side: weight rolled to the
      // toes (1) or the heels (-1); fore: weight to the nose (1) or the tail (-1); lead: the shoulders opening ahead of a turn.
      const q = .75, n1 = q * wob(.9, 1.7, 0), n2 = q * wob(1.1, 1.9, 2), n3 = q * wob(.8, 1.8, 4), n4 = q * wob(1.2, 1.9, 5), pm = st.pump, sd = st.side, fo = st.fore, L = cl(st.load - 1, -.9, 2.2);
      add.hu = -.040 * L + .115 * pm + .014 * n1; add.hf = .030 * n2 + .05 * st.drive + .05 * fo - .035 * pm; add.ht = .022 * n3 + .050 * sd; add.hp = 3 * L - 11 * pm + 2.5 * n1 + 4 * fo + 5 * sd; add.sp = 4 * L - 12 * pm + 4 * n2 + 3 * sd; add.st = 6 * n3 + 24 * st.lead + 9 * pm; add.hy = 4 * n4 + 12 * st.lead; add.sl = 3 * n2 - 9 * st.turn - 7 * sd; add.hr = 3 * n1 + 5 * pm;
      add.fa = 10 * n2 + 9 * pm + 12 * st.lead; add.fe = 9 * n3 + 30 * pm + 10 * L - 14 * st.turn - 16 * sd - 80 * st.bump; add.fb = 12 * n4 - 20 * pm + 6 * L; add.ra = 7 * n4 - 14 * pm; add.re = 11 * n1 + 24 * pm + 9 * L + 16 * st.turn + 18 * sd - 80 * st.bump; add.rb = 12 * n3 - 24 * pm + 6 * L; add.hl = .2 * L;
      const steps = Math.max(1, Math.ceil(dt / .017)), h = dt / steps;
      for (const q of KEYS) { let t = 0; for (const w in st.weights) t += POSES[w][q] * st.weights[w]; t = t / (sum || 1) + (add[q] || 0) * live; if (dt <= 0) { cur[q] = t; vel[q] = 0; } else { const [w, z] = SPR[q]; for (let i = 0; i < steps; i++) { vel[q] += ((t - cur[q]) * w * w - vel[q] * 2 * z * w) * h; cur[q] += vel[q] * h; } } } },
    add: {},
    // pos: deck centre, quat maps board (x right, y up, z nose) to world. In a fall, sep lets board and rider part.
    update(pos, quat, sep) {
      const c = cur, time = st.time, dt = st.dt; board.position.copy(sep ? sep.boardPos : pos); board.quaternion.copy(sep ? sep.boardQ : quat); board.scale.setScalar(rider.k); board.updateMatrixWorld(); const ns = st.stance > 0 ? 1 : -1; // the nose is on the left of a regular rider, the right of a goofy one
      O.copy(pos); F.set(0, 0, 1).applyQuaternion(quat); Up.set(0, 1, 0).applyQuaternion(quat); T.set(1, 0, 0).applyQuaternion(quat).multiplyScalar(-st.stance);
      const pr = cl(c.prone, 0, 1), stand = 1 - pr;
      Ub.copy(Up); if (!sep) Ub.y += .30 * stand * st.upright + Math.max(0, .2 - Up.y) * .9 * Math.max(0, st.upright); if (!sep) { Ub.normalize().addScaledVector(T, (.27 * st.turn + .13 * st.side) * stand); if (Ub.y < .62) Ub.y += (.62 - Ub.y) * .8 * stand * Math.max(0, st.upright); } Ub.addScaledVector(F, -Ub.dot(F)).normalize(); if (!sep) Ub.addScaledVector(F, (.13 * st.fore + .07 * st.drive) * stand).normalize(); Tb.copy(T).addScaledVector(Ub, -T.dot(Ub)).normalize();
      // ---- hips
      bb(c.hf, c.ht, Math.max(c.hu < .44 && pr < .1 ? .44 - .16 * (1 - Math.exp((c.hu - .44) / .16)) : c.hu, mx(.29, .1, pr)), X[0]); X[0].addScaledVector(Up, -st.bump * .8 * stand); // the legs take the chop, the head stays level
      const S = v[12].crossVectors(Ub, Tb); m.makeBasis(S, Ub, Tb); q3.setFromRotationMatrix(m);
      const lean = sep ? 0 : cl(Tb.y, -.9, .5) * stand; e1.set(c.hp * D2R + lean * .55, c.hy * D2R * ns, -c.hr * D2R * ns, 'YXZ'); q3.multiply(q1.setFromEuler(e1));
      if (pr > 0) { v[10].copy(F); v[11].copy(Up).negate(); S.crossVectors(v[10], v[11]); m.makeBasis(S, v[10], v[11]); q2.setFromRotationMatrix(m); q3.slerp(q2, pr * pr * (3 - 2 * pr)); }
      R[0].copy(q3);
      // however far the weight is thrown, both feet stay on the deck: the hips give way first
      if (pr < .3 && !st.flail) for (let i = 0; i < 3; i++) for (const s of 'LR') { const a = B['leg' + s], b = B['shin' + s], n = B['foot' + s], most = .97 * (REST[a].distanceTo(REST[b]) + REST[b].distanceTo(REST[n])), d = bs(s === (st.stance > 0 ? 'L' : 'R') ? c.nf : c.tf, -.045, .080, tmp2).sub(childPos(a)), l = d.length(); if (l > most) X[0].addScaledVector(d, (l - most) / l); }
      // ---- back: rounded and twisted a little at every level
      const turn = (i, x, y, z) => { childPos(i); R[i].copy(R[PAR[i]]).multiply(q1.setFromEuler(e1.set(x * D2R, y * D2R * ns, z * D2R * ns, 'YXZ'))); }; const lf = lean * 14;
      turn(B.spine, c.sp * .42 + lf, c.st * .25, c.sl * .35); turn(B.mid, c.sp * .38 + lf * .6, c.st * .40, c.sl * .40); turn(B.chest, c.sp * .20, c.st * .35, c.sl * .25);
      // ---- head: the eyes go first, toward where the rider is heading, as far as a neck can turn
      const Rc = R[B.chest]; Cf.set(0, 0, 1).applyQuaternion(Rc); Cu.set(0, 1, 0).applyQuaternion(Rc);
      { const want = tmp.copy(st.look || F); if (pr > .3) want.addScaledVector(Up, .15); want.normalize(); if (dt <= 0 || st.fresh) look.copy(want); else look.lerp(want, 1 - Math.exp(-dt * 7)).normalize(); const u = v[10].copy(Ub).lerp(v[11].set(0, 1, 0), .45).addScaledVector(Cu, .5); facing(look, u, q2); q3.copy(Rc).invert().multiply(q2); const w = Math.min(1, Math.abs(q3.w)), ang = 2 * Math.acos(w), lim = 1.25; q1.identity(); q3.copy(q1.slerp(q3, ang > lim ? lim / ang : 1)); childPos(B.neck); R[B.neck].copy(Rc).multiply(q1.identity().slerp(q3, .42)); childPos(B.head); R[B.head].copy(Rc).multiply(q3); }
      // ---- arms
      Hf.copy(Cf).addScaledVector(Cu, -Cf.dot(Ub)); Hf.addScaledVector(Ub, -Hf.dot(Ub)).normalize(); // straight ahead of the chest, level with the horizon the rider feels
      const nose = st.stance > 0 ? 'L' : 'R';
      for (const s of 'LR') { const front = s === nose, A = ARM[s], sd = A.sd, iC = B['clav' + s], iA = B['arm' + s], iF = B['fore' + s], iH = B['hand' + s];
        Co.set(sd, 0, 0).applyQuaternion(Rc); Ho.copy(Co).addScaledVector(Ub, -Co.dot(Ub)).addScaledVector(Hf, -Co.dot(Hf)).normalize();
        let az = front ? c.fa : c.ra, el = front ? c.fe : c.re, bend = front ? c.fb : c.rb; if (st.flail) { const f = st.flail, k = sd * 1.7; az += f * 34 * Math.sin(time * 7.1 + k); el += f * 46 * Math.sin(time * 8.3 + k * 2); bend += f * 30 * Math.sin(time * 9.7 + k); }
        bend = cl(bend, 12, 128) * D2R; az *= D2R; el = cl(el, -86, 84) * D2R; const d = v[14].copy(Hf).multiplyScalar(Math.cos(el) * Math.cos(az)).addScaledVector(Ho, Math.cos(el) * Math.sin(az)).addScaledVector(Ub, Math.sin(el));
        // what a shoulder allows, measured against the chest: only a little behind the body, not far across it
        let x = d.dot(Co), y = d.dot(Cu), z = d.dot(Cf); const back = mx(-.10, -.34, sm(-.35, -.95, y)); z = z < back + .15 ? back + .15 * Math.exp((z - back - .15) / .15) : z; x = Math.max(x, -.42); z = Math.max(z, -.12 + Math.max(0, .28 - x) * .95); y = Math.min(y, .93); { const l = Math.hypot(x, y, z); x /= l; y /= l; z /= l; }
        // the shoulder blade rises and slides forward with the arm
        childPos(iC); R[iC].copy(Rc).multiply(q1.setFromEuler(e1.set(0, sd * -mx(-7, 15, sm(-.2, .9, z)) * D2R, sd * mx(-3, 24, sm(-.7, .8, y)) * D2R, 'XYZ'))); childPos(iA);
        const reach = Math.sqrt(A.len1 * A.len1 + A.len2 * A.len2 + 2 * A.len1 * A.len2 * Math.cos(bend)), h = tmp.copy(X[iA]).addScaledVector(Co, x * reach).addScaledVector(Cu, y * reach).addScaledVector(Cf, z * reach);
        // loose hands: they lag when the body is thrown about, swing through and settle
        if (dt > 0) { if (st.fresh || h.distanceToSquared(A.last) > 4) { A.off.set(0, 0, 0); A.offV.set(0, 0, 0); A.acc.set(0, 0, 0); A.lastV.copy(h).sub(A.last).divideScalar(dt); if (h.distanceToSquared(A.last) > 4) A.lastV.set(0, 0, 0); } else { const vn = v[10].copy(h).sub(A.last).divideScalar(dt), an = v[11].copy(vn).sub(A.lastV).divideScalar(dt); A.lastV.copy(vn); an.clampLength(0, 45); A.acc.lerp(an, 1 - Math.exp(-dt * 16)); const w = 17, z2 = .7, n = Math.max(1, Math.ceil(dt / .012)), hh = dt / n; for (let i = 0; i < n; i++) { A.offV.addScaledVector(A.off, -w * w * hh).addScaledVector(A.offV, -2 * z2 * w * hh).addScaledVector(A.acc, -.5 * hh); A.off.addScaledVector(A.offV, hh); } A.off.clampLength(0, .13); } A.last.copy(h); }
        h.addScaledVector(A.off, stand);
        if (A.wet.lengthSq() > 1e-5) { const w = v[13].copy(A.wet), g = v[12].copy(h).sub(X[iA]), d0 = g.length(), zz = g.dot(Cf), c0 = w.dot(Cf); if (c0 < 0) w.addScaledVector(Cf, cl(.02 - zz - c0, 0, -c0)); g.add(w); if (g.length() < d0 * .85) g.setLength(d0 * .85); h.copy(X[iA]).add(g); } // the wall of the wave can move a hand, but not behind the back
        const grip = (front ? c.gf : c.gr) * stand; if (grip > .02) { front ? bs(.17, -.240, .005, v[14]) : bs(-.04, .245, .005, v[14]); h.lerp(v[14], grip); } // a hand on the rail
        pushOut(h, X[0], X[B.chest], .20); pushOut(h, X[B.neck], X[B.head], .17);
        if (pr > .02) { const ph = st.paddle * 6.283 + (s === 'L' ? 0 : Math.PI), pw = st.paddleOn ? 1 : 0, side = v[13].crossVectors(F, Up).multiplyScalar(-sd), hands = mx(-.22, -.05, sm(.72, 1, pr)); bs(c.hf + mx(.34, .62, sm(.72, 1, pr)) + pw * Math.cos(ph) * .42, 0, c.hu + hands + pw * (.02 - Math.sin(ph) * .26), v[14]).addScaledVector(side, .25 + pw * .06); h.lerp(v[14], sm(0, .6, pr)); }
        { const t = v[14].copy(h).sub(X[B.chest]).applyQuaternion(q1.copy(Rc).invert()); if (dt > 0 && A.on) { const g = v[13].copy(t).sub(A.loc).multiplyScalar(1 - Math.exp(-dt * 38)).clampLength(0, 8.5 * dt); A.loc.add(g); } else A.loc.copy(t); A.on = !st.fresh; h.copy(A.loc).applyQuaternion(Rc).add(X[B.chest]); } // no arm moves faster than muscle can take it
        // elbows hang down and behind the arm; overhead they open to the side
        { const up = sm(.15, .85, y); pole.copy(Co).multiplyScalar(mx(.45, 1, up)).addScaledVector(Cu, mx(-.62, -.12, up)).addScaledVector(Cf, mx(-.48, -.12, up)); if (pr > .3) pole.lerp(v[14].crossVectors(F, Up).multiplyScalar(-sd * .75).addScaledVector(Up, .8), sm(.3, .8, pr)); }
        limb(iA, iF, iH, h, pole, A.rp, .985);
        // half the roll of the upper arm is taken up by the shoulder, so the sleeve doesn't wring
        const iD = B['delt' + s]; X[iD].copy(X[iA]); { const r0 = v[10].copy(REST[iF]).sub(REST[iA]).normalize().applyQuaternion(R[iC]), r1 = v[11].copy(X[iF]).sub(X[iA]).normalize(); q1.setFromUnitVectors(r0, r1).multiply(R[iC]); R[iD].copy(q1).slerp(R[iA], .45); }
        // palms turn to the water, the forearm sharing the twist
        { const ax = v[10].copy(X[iH]).sub(X[iF]).normalize(), pn = v[11].copy(A.palm).applyQuaternion(R[iF]); pn.addScaledVector(ax, -pn.dot(ax)).normalize(); const w = v[12].copy(Ub).multiplyScalar(-1).addScaledVector(Hf, .25).addScaledVector(Ho, -.8 * sm(-.5, -.95, y)); if (c.fi > .3) w.copy(Hf).multiplyScalar(-1); if (grip > .3) w.copy(T).multiplyScalar(front ? 1 : -1).addScaledVector(Up, -.4); w.addScaledVector(ax, -w.dot(ax)); let tw = w.lengthSq() < .04 ? 0 : Math.atan2(v[13].crossVectors(pn, w).dot(ax), pn.dot(w)); tw = cl(tw, -1.25, 1.25) * (1 - .8 * pr); A.tw = dt > 0 ? A.tw + (tw - A.tw) * (1 - Math.exp(-dt * 9)) : tw; const iT = B['twst' + s]; childPos(iT); R[iT].setFromAxisAngle(ax, A.tw * .5).multiply(R[iF]); R[iH].setFromAxisAngle(ax, A.tw).multiply(R[iF]); }
        // wrist and fingers give a little
        const wr = cl(A.offV.dot(Ub) * -.10, -.4, .4) + .12 + .10 * wob(1.4, 2.6, sd * 3), fi = c.fi, gp = grip, cu = .24 + .10 * wob(.9, 1.7, sd * 2); const bendF = (i, a, axv) => { childPos(i); R[i].copy(R[PAR[i]]).multiply(q1.setFromAxisAngle(axv, a)); }; R[iH].multiply(q1.setFromAxisAngle(A.curl, -wr * (1 - pr)));
        bendF(B['fing' + s], mx(cu * .7, 1.35, Math.max(fi, gp * .8)), A.curl); bendF(B['fin2' + s], mx(cu * 1.2, 1.5, Math.max(fi, gp * .6)), A.curl); bendF(B['thum' + s], mx(.10, .5, fi), A.curl);
        // ---- legs: feet planted, knees over the toes, the back knee tucked in
        const iL = B['leg' + s], iK = B['shin' + s], iN = B['foot' + s], yaw = front ? .62 : .10 + .12 * c.kt, lift = front ? 0 : cl(c.hl, 0, 1.2) * .42 * stand, ff = front ? c.nf : c.tf;
        v[10].copy(T).multiplyScalar(Math.cos(yaw)).addScaledVector(F, Math.sin(yaw)); v[11].copy(Up); S.crossVectors(v[11], v[10]); m.makeBasis(S, v[11], v[10]); q3.setFromRotationMatrix(m); // foot frame
        const foot = Q3.copy(q3).multiply(q1.setFromAxisAngle(kneeX, lift)); bs(ff, -.045, .080, tmp2); if (lift > 0) { const bl = v[13].copy(REST[B['toes' + s]]).sub(REST[iN]); tmp2.add(v[14].copy(bl).applyQuaternion(q3)).sub(v[14].copy(bl).applyQuaternion(foot)); }
        if (pr > .02) { const side = v[13].crossVectors(F, Up).multiplyScalar(-sd), lie = sm(.75, 1, pr); bs(mx(ff, -.95, lie), mx(-.03, 0, lie), .12, v[14]).addScaledVector(side, .10 * lie + .05); tmp2.lerp(v[14], sm(.3, 1, pr)); }
        if (st.flail) tmp2.addScaledVector(Up, (.10 + Math.sin(time * 6 + sd) * .16) * st.flail).addScaledVector(T, (.05 + Math.cos(time * 6.7 + sd * 1.4) * .14) * st.flail).addScaledVector(F, Math.sin(time * 5.3 + sd * 2) * .10 * st.flail);
        const kn = wob(1.1, 1.7, front ? 1 : 3) * .04 + st.turn * .10; pole.copy(T).multiplyScalar(front ? 1 : 1 - .30 * c.kt).addScaledVector(F, (front ? .52 : .12 + .62 * c.kt) + kn).addScaledVector(Up, .15); if (pr > .5) { const lie = sm(.8, 1, pr); pole.lerp(v[14].copy(Up).addScaledVector(T, .9).addScaledVector(F, .4), sm(.5, .7, pr)).lerp(v[14].copy(Up).negate().addScaledVector(F, .2), lie); }
        childPos(iL); { const kd = v[13].copy(tmp2).sub(X[iL]).normalize(), t = pole.addScaledVector(kd, -pole.dot(kd)).normalize().applyQuaternion(q1.copy(quat).invert()); if (dt > 0 && A.on) A.knee.lerp(t, 1 - Math.exp(-dt * 13)).addScaledVector(kneeX, .001).normalize(); else A.knee.copy(t); pole.copy(A.knee).applyQuaternion(quat); } // knees swing across, they don't jump
        limb(iL, iK, iN, tmp2, pole, kneeRest, .985);
        q2.copy(foot); if (pr > .3) { q1.copy(R[iK]).multiply(q3.setFromEuler(e1.set(1.1, 0, 0))); q2.slerp(q1, sm(.7, 1, pr)); } if (st.flail) q2.slerp(q1.copy(R[iK]).multiply(q3.setFromEuler(e1.set(.5, 0, 0))), st.flail); R[iN].copy(q2); childPos(B['toes' + s]); R[B['toes' + s]].copy(q2); if (lift > 0) R[B['toes' + s]].multiply(q1.setFromAxisAngle(kneeX, -lift)); }
      st.fresh = false;
      for (let i = 0; i < NB; i++) { m.makeRotationFromQuaternion(R[i]); const a = m.elements, r = REST[i], p = X[i]; for (let k = 0; k < 3; k++) bones[i * 3 + k].set(a[k], a[4 + k], a[8 + k], p.getComponent(k) - (a[k] * r.x + a[4 + k] * r.y + a[8 + k] * r.z)); }
      // capsules used by the water for reflection and shadow
      const C = shared.uCap.value, E = shared.uCapB.value; const cap = (i, a, b, r) => { C[i].set(a.x, a.y, a.z, r); E[i].set(b.x, b.y, b.z, 0); };
      cap(0, X[0], X[B.chest], .15); cap(1, X[B.chest], X[B.neck], .16); tmp.set(0, .13, .02).applyQuaternion(R[B.head]).add(X[B.head]); cap(2, X[B.head], tmp, .095);
      let i = 3; for (const s of 'LR') { cap(i++, X[B['leg' + s]], X[B['shin' + s]], .085); cap(i++, X[B['shin' + s]], X[B['foot' + s]], .055); cap(i++, X[B['arm' + s]], X[B['fore' + s]], .048); }
      tmp.set(0, 0, .80).applyQuaternion(board.quaternion).add(board.position); tmp2.set(0, 0, -.80).applyQuaternion(board.quaternion).add(board.position); cap(9, tmp, tmp2, .13); cap(10, X[B.foreL], X[B.handL], .04);
      // everything above is in metres around the deck; bring it to the size it has beside this wave
      const k = rider.k; if (k !== 1) { const o = [O.x, O.y, O.z], bp = board.position, b0 = [bp.x, bp.y, bp.z]; for (let i = 0; i < NB * 3; i++) { const b = bones[i]; b.x *= k; b.y *= k; b.z *= k; b.w = o[i % 3] + (b.w - o[i % 3]) * k; } for (let i = 0; i < NCAP; i++) { const p = i === 9 ? b0 : o; for (const c of [C[i], E[i]]) c.set(p[0] + (c.x - p[0]) * k, p[1] + (c.y - p[1]) * k, p[2] + (c.z - p[2]) * k, c.w * k); } for (const x of X) x.sub(O).multiplyScalar(k).add(O); }
      shared.uBody.value.set(X[0].x, X[0].y, X[0].z, 1.25 * k);
    } };
  return rider;
}
