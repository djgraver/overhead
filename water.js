// How the water looks: reflection, light passing through the thin parts of the wave, foam, aerated water.
import * as THREE from './three.module.min.js';
import { GLSL_WAVE, M, C, uniforms as WU } from './wave.js';
import { GLSL_SKY } from './sky.js';
export const NCAP = 11;

const VERT = /* glsl */`precision highp float; precision highp int; precision highp sampler2D;
in vec3 position; uniform mat4 projectionMatrix, viewMatrix; uniform float uSnap,uDet; uniform vec3 uCam; uniform sampler2D tFoam;
${GLSL_WAVE}
out vec3 vP,vN; out vec2 vMat; out vec4 vB; out vec4 vF; out vec2 vArc; flat out float vU;
// lumps of whitewater
float billow(vec2 q,float t){ q*=sqrt(uDet); return textureLod(tFoam,q/6.1+vec2(.013,-.021)*t,4.6).b*.60+textureLod(tFoam,q/2.3+vec2(-.05,.06)*t,5.4).b*.40; }
float bfoam(Surf s,int u){ float f=smoothstep(82.,92.,s.row)*(1.-s.e); return f*smoothstep(.45,.95,s.foam); }
vec3 disp(Surf s,int u,float a,vec3 n){ float w=bfoam(s,u); if(w<=0.) return s.p; float b=billow(vec2(s.p.x,a),uTime); float amp=(.62*smoothstep(83.,97.,s.row)+.22)*mix(1.,.5,smoothstep(112.,143.,s.row)); return s.p+n*w*amp*(b-.42); }
void main(){
  float xw=position.x+uSnap; int u=int(position.y+.5); int um=max(u-1,0), up=min(u+1,NUi-1);
  Surf s=surfAt(xw,u); float e=.12+.004*abs(position.x);
  Surf a=surfAt(xw,um), b=surfAt(xw,up), c=surfAt(xw-e,u), d=surfAt(xw+e,u);
  vec3 n=normalize(cross(b.p-a.p,d.p-c.p)); vec4 C4=tabAt(tC,u,s);
  vec3 p=s.p;
  if(bfoam(s,u)>0.){
    vec4 Ca=tabAt(tC,um,s), Cb=tabAt(tC,up,s);
    p=disp(s,u,C4.x,n); vec3 pa=disp(a,um,Ca.x,n), pb=disp(b,up,Cb.x,n), pc=disp(c,u,C4.x,n), pd=disp(d,u,C4.x,n); n=normalize(cross(pb-pa,pd-pc)+n*1e-5);
  }
  vP=p; vN=n; vMat=vec2(xw,s.label+uCt); vB=tabAt(tB,u,s); vF=vec4(s.foam,s.s,smoothstep(82.,90.,s.row)*(1.-smoothstep(0.,.8,s.e)),s.e); vArc=vec2(C4.x,C4.y); vU=position.y;
  gl_Position=projectionMatrix*viewMatrix*vec4(p,1.);
}`;

const FRAG = /* glsl */`precision highp float; precision highp sampler2D;
in vec3 vP,vN; in vec2 vMat; in vec4 vB; in vec4 vF; in vec2 vArc; flat in float vU; out vec4 oC;
uniform vec3 uCam,uDeep,uScat,uAbs,uAmb; uniform float uFade,uDet; uniform float uTime,uXb; // uDet: ripples and foam keep their own size, so they are finer beside a big wave and coarser beside a small one
 uniform sampler2D tFoam,tWater; uniform vec4 uCap[${NCAP}]; uniform vec4 uCapB[${NCAP}]; uniform vec4 uBody;
uniform float uTurq;
${GLSL_SKY}
vec2 slope(vec2 q,float tile){ return (texture(tWater,q/tile).rg*2.-1.); }
// soft shadow / reflection of the surfer, as a chain of capsules
float capOcc(vec3 ro,vec3 rd,float soft){
  vec3 oc=uBody.xyz-ro; float t0=dot(oc,rd); vec3 cp=oc-rd*max(t0,0.); float rr=uBody.w+soft*max(t0,0.); if(dot(cp,cp)>rr*rr||t0<-uBody.w) return 0.;
  float o=0.; for(int i=0;i<${NCAP};i++){ vec3 a=uCap[i].xyz-ro, ba=uCapB[i].xyz-uCap[i].xyz; float r=uCap[i].w;
    float bb=dot(ba,ba), bd=dot(ba,rd), ad=dot(a,rd), ab=dot(a,ba); float den=bb-bd*bd; float h=clamp((ad*bd-ab)/max(den,1e-4),0.,1.); vec3 q=a+ba*h; float t=max(dot(q,rd),0.); float dist=length(q-rd*t); float s=.03+soft*t; if(t>0.) o=max(o,(1.-smoothstep(r-s*.5,r+s,dist))); }
  return o; }
float gL; float hF(vec2 q){ q*=sqrt(uDet); return textureLod(tFoam,q/6.1+vec2(.013,-.021)*uTime,gL).b*.42+textureLod(tFoam,q/2.3+vec2(-.05,.06)*uTime,gL+1.).b*.32+textureLod(tFoam,q/.83+vec2(.09,-.11)*uTime,gL+2.3).b*.20+textureLod(tFoam,q/.31+vec2(.1,-.2)*uTime,gL+3.).b*.09; }
void main(){
  vec3 V=uCam-vP; float dist=length(V); V/=dist; vec3 Ng=normalize(vN); float foamW=vF.x, s=vF.y, bore=vF.z;
  float tipE=smoothstep(7.,2.5,abs(vU-${M.TIP}.))*smoothstep(-.8,2.2,s)*(1.-bore); foamW=max(foamW,.92*tipE);   // the torn edge of the lip is all spray
  // ---- ripples, carried and stretched with the water itself
  vec2 m=vMat, mt=m*uDet; float ds=sqrt(uDet), big=smoothstep(1.35,3.6,uDet), sml=smoothstep(.95,.45,uDet); float near=smoothstep(26.,9.,abs(vP.z)); float chop=mix(1.,.40,near);
  vec2 dh=slope(m*ds+vec2(.35,.5)*uTime,31.)*.15*chop+slope(mt*mat2(.8,.6,-.6,.8)+vec2(-.3,.45)*uTime,11.)*.17*mix(1.,.85,near)+slope(mt*mat2(.92,-.39,.39,.92)+vec2(.12,-.2)*uTime,3.7)*.24+slope(mt*mat2(.6,.8,-.8,.6)+vec2(-.1,.15)*uTime,1.45)*.17*smoothstep(40.,8.,dist); dh*=1.+.30*big-.25*sml;
  dh*=(1.-.6*smoothstep(40.,400.,dist))*mix(1.,.76,near*smoothstep(.75,.3,Ng.y));
  vec3 sx=dFdx(vP), sy=dFdy(vP); vec2 mx=dFdx(m), my=dFdy(m); vec3 R1=cross(sy,Ng), R2=cross(Ng,sx); float det=dot(sx,R1);
  vec3 g=(dot(dh,mx)*R1+dot(dh,my)*R2)*sign(det)/max(abs(det),1e-9); float gl=length(g); g*=min(1.,.42/max(gl,1e-5)); if(any(isnan(g))||any(isinf(g))) g=vec3(0.);
  vec3 N=normalize(Ng-g); if(dot(N,V)<.02) N=normalize(N+V*(.02-dot(N,V))*1.02);

  // ---- foam cover; beside a big wave it is broken up and drawn out into long lines up the face, so the pattern never repeats
  if(big>0.){ vec2 wp=vec2(textureLod(tFoam,m/61.,5.).b,textureLod(tFoam,m/61.+.41,5.).b)-.5; mt+=big*(wp*9.+(vec2(textureLod(tFoam,m*mat2(.8,.6,-.6,.8)/17.,5.).b,textureLod(tFoam,m*mat2(.8,.6,-.6,.8)/17.+.37,5.).b)-.5)*2.4); mt.y*=1.-.45*big; }
  vec2 fm=mix(m,vec2(vP.x,vArc.x+vP.z*0.),bore);
  float patchy=texture(tFoam,m*ds/97.).b*.6+texture(tFoam,m*ds/41.+.3).b*.4;
  float lace=mix(texture(tFoam,mt/8.).r,texture(tFoam,mt/15.+.2).r,smoothstep(6.,14.,vP.z)), lace2=mix(texture(tFoam,mt/2.9+.37).r,texture(tFoam,mt/5.3+.37).r,smoothstep(6.,14.,vP.z)), bub=texture(tFoam,fm*uDet/1.15).g;
  float frontField=smoothstep(7.,24.,vP.z)*(1.-smoothstep(90.,260.,vP.z)); float backField=smoothstep(-6.,-14.,vP.z)*(1.-smoothstep(-70.,-30.,-abs(vP.z)))*smoothstep(0.,40.,s);
  float cov=.012+.34*mix(1.,.74,smoothstep(14.,34.,vP.z))*frontField*smoothstep(.36,.72,patchy)+.55*backField*exp(-max(s-20.,0.)*.012)+.11*smoothstep(-4.5,1.,-abs(vP.z-3.2))*smoothstep(.48,.85,patchy);
  cov+=.75*smoothstep(9.8,12.,s)*(1.-bore*.5)*smoothstep(${M.LAND+34}.,${M.LAND+4}.,vU)*step(${M.LAND}.,vU);
  if(big>0.) cov*=mix(1.,.12+1.0*smoothstep(.36,.70,texture(tFoam,m*vec2(1.,.45)/17.).b*.6+texture(tFoam,m*vec2(1.,.4)/6.1+.6).b*.4),big);
  float L=max(lace,lace2*.94-.02);
  cov*=1.-.8*uFade*vF.w; // deep water beyond the reef is clean
  L+=(bub-.5)*.10; float fSurf=smoothstep(1.-cov-.10,1.-cov+.16,L); fSurf*=fSurf*(3.-2.*fSurf)*.35+.65; fSurf*=smoothstep(.0,.05,cov);
  // white streaks drawn down the throwing lip
  float sX=vP.x*ds; float streak=texture(tFoam,vec2(sX/1.7,vArc.x/14.-uTime*.16)).r*.40+texture(tFoam,vec2(sX/.55+.4,vArc.x/7.-uTime*.34)).r*.35+texture(tFoam,vec2(sX/.21+.7,vArc.x/3.2-uTime*.7)).g*.25;
  float rag=texture(tFoam,vec2(sX/6.3,.37+uTime*.012)).b*.7+texture(tFoam,vec2(sX/1.9,.71+uTime*.03)).b*.6; float fl=clamp(foamW*mix(.35+1.05*rag,1.,bore),0.,1.); float fLip=smoothstep(.96-fl*.98,1.62-fl*.98,streak+(bub-.5)*.22)*(1.-bore)*step(.01,fl); fLip=max(fLip,fl*fl*.42*(.6+.6*bub)*(1.-bore));
  { float fall=smoothstep(3.,10.,s)*(1.-bore), reach=mix(3.,20.,fall), k=clamp(1.-abs(vU-${M.TIP}.)/reach,0.,1.); fLip=max(fLip,step(vU,${M.TIP}.5)*fall*smoothstep(.62,.95,streak*.75+(bub-.5)*.35+k*.62)); }
  gL=max(log2(dist*.42*ds),1.); float bl=.6; if(bore>.005) bl=hF(vec2(vP.x,vArc.x));
  float fBore=bore*smoothstep(1.-fl*1.12,1.22-fl*1.12,.30*bub+.70*mix(streak,bl,.5));
  fLip=max(fLip,tipE*(.75+.25*bub)); fBore=max(fBore,bore*smoothstep(.35,.9,fl)*(.72+.2*bl)); float foam=max(max(fSurf*.94,fLip),fBore);
  // once the lip has landed everything behind it is churned white; beside a big wave the spray is too fine to hide bare water there
  if(s>10.4&&vF.w<1.){ float cL=clamp(log2(dist*.12*ds),0.,6.), c0=textureLod(tFoam,vec2(vP.x,vArc.x)*ds/5.1,cL).b; float churn=smoothstep(12.2,14.2,s)*(1.-vF.w)*smoothstep(${M.IC+4}.,${M.IC+22}.,vU)*smoothstep(0.,14.,mix(${M.LAND-10}.,${M.LAND+44}.,smoothstep(12.6,15.6,s))+c0*10.-vU); churn=max(churn,smoothstep(10.4,11.8,s)*(1.-vF.w)*step(${M.LAND-2}.,vU)*smoothstep(${M.LAND+70}.,${M.LAND+40}.,vU)*smoothstep(.0,.28,vP.y+(c0-.5)*.3)); float c2=textureLod(tFoam,vec2(vP.x,vArc.x)*uDet/2.3,cL).b*.6+bub*.4; foam=max(foam,churn*mix(.45,1.,big)*(.70+.30*c2)*smoothstep(-.1,.25,c2+churn-.75)); }
  // the board sits in the water: it shades the skin of it along both rails, and white water peels off from the front foot back
  float seat=0.; { vec3 bd=vP-uBody.xyz; float bk=uBody.w/1.25; if(dot(bd,bd)<9.*bk*bk){ vec3 e=uCapB[9].xyz-uCap[9].xyz, d=vP-uCap[9].xyz; float t=dot(d,e)/dot(e,e), r=length(d-e*t)/bk, w=.215*smoothstep(-.14,.34,t)*(1.-.32*smoothstep(.70,1.05,t)); seat=smoothstep(w+.17,w-.04,r)*smoothstep(-.16,.0,t)*smoothstep(1.16,1.0,t);
    // the wave draws the wake up the face as it leaves the tail
    vec3 side2=normalize(cross(e,Ng)); float rise=dot(side2,normalize(vec3(0.,Ng.z,-Ng.y))), past=max(t-.62,0.), y=dot(d-e*t,side2)/bk-past*.95*rise, x=t*1.6, lee=.5+.5*rise*sign(y); vec2 fl2=vec2(x*.55-uTime*3.1,y*2.3);
    float open2=mix(.05+.10*max(t-.42,0.),.035+.17*max(t-.42,0.),lee), wl=(abs(y)-w*smoothstep(1.35,.92,t))/open2, nz=texture(tFoam,fl2).r*.55+texture(tFoam,fl2*2.3+.4).r*.45; float peel=smoothstep(.95,.25,wl+(1.-nz)*1.1-.35)*smoothstep(.30,.62,t)*smoothstep(1.75,1.05,t)*uCapB[9].w; foam=max(foam,peel*(.62+.4*nz)); } }
  // milky, bubble-filled water around and under the foam
  float aer=clamp(textureLod(tFoam,mt/8.,4.).r*max(cov-.07,0.)*3.2+.55*fl*(1.-bore)+.8*bore*fl,0.,1.);

  if(bore>.4){ float ev=abs(dot(Ng,V)); float dz=texture(tFoam,vec2(vP.x,vArc.x)/.83+uTime*.05).g*.55+texture(tFoam,vec2(vP.x,vArc.x)/2.9).b*.45; if(ev<(dz-.25)*.62*bore*smoothstep(80.,20.,dist)*smoothstep(.15,.6,fl)) discard; }
  // ---- light inside the water
  vec3 L0=uSun; float up=N.y*.5+.5;
  vec2 Np=normalize(Ng.zy+1e-5); float lo=vB.x, hi=vB.y; 
  float aN=atan(Np.y,Np.x); if(aN<-1.6) aN+=6.2831853; float open=clamp((sin(clamp(hi-aN,-1.5708,1.5708))-sin(clamp(lo-aN,-1.5708,1.5708)))*.5,0.,1.); 
  float skyVis=mix(open,1.,.52);
  float sunA=atan(L0.y,L0.z); float sunVis=smoothstep(lo-.10,lo+.14,sunA)*(1.-smoothstep(hi-.14,hi+.10,sunA)); 
  // tube light: comes in from the open shoulder (+x) and fades toward the foam ball
  float tube=1.-smoothstep(.05,.45,open);
  float cap=0.; if(dot(vP.xyz-uBody.xyz,vP.xyz-uBody.xyz)<160.) cap=capOcc(vP+Ng*.02,L0,.05);
  sunVis*=1.-.85*cap;
  float thick=vB.w, back=vB.z; float nl=max(dot(N,L0),0.);
  vec3 amb=uAmb*skyVis; 
  vec3 thru=exp(-uAbs*max(thick,.05)*1.25), thruB=exp(-uAbs*max(back,.05)*1.15);
  float backSun=max(dot(normalize(vec3(L0.x*.35,L0.y,L0.z)),normalize(vec3(0.,.62,-.79))),0.);
  float topSun=smoothstep(.0,.5,L0.y);
  vec3 body=mix(uDeep,uScat,.34+.5*skyVis*up);
  vec3 col=body*(amb*1.05+uSunCol*uSunI*.23*(sunVis*(.35+.65*nl)));
  col*=clamp(1.+(N.y-Ng.y)*2.6+(dot(N,L0)-dot(Ng,L0))*1.1,.35,2.2);
  float inW=smoothstep(4.45,.9,vB.w); float standing=smoothstep(-46.,-14.,s)*smoothstep(3.,-6.,s)*smoothstep(${M.INNER+8}.,${M.TIP+4}.,vU)*smoothstep(${M.IC-8}.,${M.IC+16}.,vU)*(1.-bore);
  col+=uScat*1.15*(uAmb*.62*thru+uSunCol*uSunI*(.36*thruB*(.35*topSun+.9*backSun)+.22*thru*topSun))*inW*(1.-bore*.6);
  col+=uScat*vec3(.92,1.25,1.05)*standing*(uAmb*.17+uSunCol*uSunI*.075*(.35+.65*sunVis))*(.75+.5*texture(tFoam,m/23.).b);
  col=mix(col,uTurq*mix(uScat*2.3,vec3(.50,.74,.70),.42)*(amb*.95+uSunCol*uSunI*.26*(sunVis*.8+.2)+uAmb*.25*thru),aer*.62);

  { float ray=texture(tFoam,vec2(sX/1.9,vArc.x/16.)).r*.6+texture(tFoam,vec2(sX/.5,vArc.x/9.)).r*.4; float in2=tube*(1.-bore)*step(${M.TIP-6}.,vU)*step(vU,${M.LAND}.); float deepT=smoothstep(2.,14.,s); col+=in2*(vec3(.26,.50,.45)*(.24+.62*deepT)*(.45+1.0*ray*ray))*(uAmb*.75+uSunCol*uSunI*.10); }
  // ---- reflection
  vec3 R=reflect(-V,N); float nv=max(dot(N,V),0.); float fres=.035+.965*pow(1.-nv,5.); fres*=mix(1.,.62,smoothstep(20.,300.,dist));
  float aR=atan(R.y,R.z); if(aR<-1.6) aR+=6.2831853; float vis=smoothstep(lo-.16,lo+.10,aR)*(1.-smoothstep(hi-.26,hi+.26,aR)); float upFace=smoothstep(hi+1.1,hi+.05,aR);
  float side=R.x*R.x; float along=mix(.62,1.,smoothstep(-.1,.6,R.x)); vis=mix(vis,along*(1.-.55*tube*smoothstep(.3,-.6,R.x)),smoothstep(.22,.8,side)); 
  float lod=clamp(2.2+log2(1.+dist*.035),2.,6.); vec3 refl=skyAt(normalize(vec3(R.x,abs(R.y)+.015,R.z)),lod);
  vec3 under=(uScat*1.25+uDeep)*(uAmb*.75+uSunCol*uSunI*.18)*(.55+.45*open)*mix(1.,mix(.62,1.22,upFace*upFace),1.-tube)+vec3(.35,.42,.42)*uAmb*.25*tube;   // the wave mirrored in itself
  refl=mix(under,refl,vis);
  float body2=dot(vP-uBody.xyz,vP-uBody.xyz); if(body2<200.){ float rc=capOcc(vP+Ng*.02,normalize(mix(R,reflect(-V,Ng),.45)),.03); rc*=mix(.35,1.,smoothstep(-.25,.15,Ng.y))*smoothstep(13.,4.,vP.z-uBody.z+2.)*mix(.22,1.,smoothstep(2.6,1.3,sqrt(body2)*1.25/uBody.w)); /* rippled water keeps the mirror image close to the board */ refl*=1.-.75*rc; col*=1.-.40*rc*smoothstep(.0,.35,1.-nv*.8); }
  col=mix(col,refl,fres*(1.-.8*seat)); col*=1.-.62*seat;
  // sun glitter
  vec3 H=normalize(L0+V); float rough=mix(.055,.16,smoothstep(8.,160.,dist)); float a2=rough*rough; a2*=a2; a2=max(a2,1.2e-4); float nh=max(dot(N,H),0.); float dd=nh*nh*(a2-1.)+1.; float spec=a2/(3.14159*dd*dd)*(.02+.98*pow(1.-max(dot(H,V),0.),5.))/(4.*max(max(dot(N,L0),nv),.08))*nl;
  col+=uSunCol*uSunI*min(spec,14.)*sunVis*(1.-foam);

  // ---- foam shading
  vec2 fq=vec2(vP.x,vArc.x); float fe=.05+dist*.0016; vec2 fh=vec2(0.); if(bore>.005) fh=vec2(hF(fq+vec2(fe,0.))-hF(fq-vec2(fe,0.)),hF(fq+vec2(0.,fe))-hF(fq-vec2(0.,fe)))/(2.*fe*ds)*.62*bore;
  vec2 qx=dFdx(fq), qy=dFdy(fq); vec3 gf=(dot(fh,qx)*R1+dot(fh,qy)*R2)*sign(det)/max(abs(det),1e-9); float gfl=length(gf); gf*=min(1.,1.15/max(gfl,1e-5)); if(any(isnan(gf))||any(isinf(gf))) gf=vec3(0.);
  vec3 Nf=normalize(Ng-gf); float wrap=max(clamp((dot(Nf,L0)+.35)/1.35,0.,1.),.6*tipE); float cav=mix(1.,smoothstep(.12,.72,bl)*.46+.54,bore);
  vec3 fc=vec3(.93,.96,.97)*(uAmb*1.02*mix(skyVis,1.,max(.85*bore,.9*tipE))*(.62+.38*Nf.y)*cav+uSunCol*uSunI*.36*wrap*mix(sunVis,1.,max(.30+.45*bore,.8*tipE))*mix(1.,cav,.7));
  fc+=vec3(.16,.30,.34)*uAmb*(1.-cav)*bore+uScat*1.4*uAmb*(1.-skyVis)*(1.-bore)*.8; float gr=texture(tFoam,vec2(vP.x,vArc.x*.7)*uDet/.47+vec2(.2,-.5)*uTime).g*.5+texture(tFoam,vec2(vP.x*.9,vArc.x*.35)*ds/1.3+vec2(0.,-.3)*uTime).r*.5; fc*=mix(mix(.86,1.08,bub),.80+.30*gr,bore);
  fc=mix(fc,vec3(.80,.87,.93)*(uAmb*.92+uSunCol*uSunI*.17),.42*bore); float thin=mix(.80,1.,bore); col=mix(col,fc,foam*thin);

  // ---- haze toward the horizon
  float hz=1.-exp(-pow(dist*.00105,1.25)); vec3 hd=normalize(vec3(-V.x,.012,-V.z)); col=mix(col,skyAt(hd,3.),hz);
  oC=vec4(max(col,0.),1.);
}`;
export function waterMaterial(shared) {
  return new THREE.RawShaderMaterial({ glslVersion: THREE.GLSL3, vertexShader: VERT, fragmentShader: FRAG, uniforms: Object.assign(shared, WU), side: THREE.FrontSide });
}
