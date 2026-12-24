// The line-up from above.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled;

#include "output.gdshaderinc"

uniform vec4 uW[9];
uniform float uS;
uniform sampler2D tFoam : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 uCam;
uniform vec3 uDeep;
uniform vec3 uScat;
uniform vec3 uAmb;
uniform float uTime;
uniform float uTurq;
uniform sampler2D tWater : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tSky : repeat_enable, filter_linear_mipmap; // a quarter size copy of the sky, so level 0 here is level 2 of the full one
uniform vec3 uSun;
uniform vec3 uSunCol;
uniform vec3 uHaze;
uniform float uSunI;

varying vec3 vP;

// crest z, height, seed, chosen
float reef(float x){ return -40.0+10.120*log(1.+exp(min(30.,(x+24.)/11.0))); }
float bend(float x){ float a=max(x-6.,0.),b=max(-x-26.,0.); return -.0016*a*a/(1.+a*.006)-.0011*b*b/(1.+b*.006); }
// the reef ends on the right: past it the water is deep, a wave stops breaking and runs on as a swell
float deepX(vec2 p){ return smoothstep(34.,62.,p.x+3.*sin(p.y*.09)); }
// one crest at a point: height and its slope toward shore. d: metres in front of the crest, b: metres since it started to break
float crest(vec4 w,vec2 p,out float d,out float b,out float dh){ float x=p.x; float zc=w.x+bend(x)+.9*sin(x*.043+w.z)+.45*sin(x*.117+w.z*1.7); d=p.y-zc; b=zc-reef(x)+(min(w.y,6.)-3.9)*4.+1.6*sin(x*.21+w.z*3.)+.9*sin(x*.53+w.z);
  float dp=deepX(p); b=mix(b,min(b,-7.),dp);
  float near=smoothstep(-95.,-2.,b), br=smoothstep(1.,9.,b); float wf=mix(mix(12.5,3.7,near*near*(1.6-.6*near)),2.6,br), wb=mix(mix(19.,12.5,near),8.,br); float A=w.y*(1.-.45*dp)*mix(.55,1.,smoothstep(-150.,-3.,b))*mix(1.,.46,smoothstep(3.,26.,b))*(1.-.55*smoothstep(35.,190.,abs(x-10.))); wf*=uS; wb*=uS;
  float k=d>0.?wf:wb, t=exp(-2.*min(abs(d)/k,20.)), s2=4.*t/((1.+t)*(1.+t)), th=(1.-t)/(1.+t)*sign(d); dh=-2.*A/k*th*s2; return A*s2; }

void vertex(){ vec2 p=VERTEX.xz; float h=0.; for(int i=0;i<9;i++){ if(uW[i].y<.1) continue; float d,b,dh; float a=crest(uW[i],p,d,b,dh); h+=a; float bo=smoothstep(3.,8.,b)*smoothstep(3.4,1.,d)*smoothstep(-8.,-2.,d); if(bo>0.) h+=bo*uW[i].y*.20*(textureLod(tFoam,p/9.,3.).b-.35); } vP=vec3(p.x,h,p.y); POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(vP,1.); }

vec3 skyAt(vec3 d,float lod){ vec2 uv=vec2(atan(d.z,d.x)/6.2831853+.5,asin(clamp(d.y,-1.,1.))/3.14159265+.5); return textureLod(tSky,uv,max(lod-2.,0.)).rgb; }
 
     // crest z, height, seed, chosen

// the reef ends on the right: past it the water is deep, a wave stops breaking and runs on as a swell

// one crest at a point: height and its slope toward shore. d: metres in front of the crest, b: metres since it started to break

vec2 slope(vec2 q,float tile){ return texture(tWater,q/tile).rg*2.-1.; }
void fragment(){
  vec2 p=vP.xz; vec3 V=uCam-vP; float dist=length(V); V/=dist;
  float n1=texture(tFoam,p/41.+.3).b, n2=texture(tFoam,p/13.+.7).b, n3=texture(tFoam,p/4.7).b; float rag=(n2-.5)*1.4+(n3-.5)*1.2;
  float gz=0.,gx=0.,cov=0.,bore=0.,lip=0.,plume=0.,shade=0.,glow=0.,ring=0.,edge=0.; 
  for(int i=0;i<9;i++){ vec4 w=uW[i]; if(w.y<.1) continue; float d,b,dh; float h=crest(w,p,d,b,dh); gz+=dh; gx-=dh*(bend(p.x+.5)-bend(p.x-.5)+.039*cos(p.x*.043+w.z)+.053*cos(p.x*.117+w.z*1.7));
    d/=uS; float z0=mix(p.y-reef(p.x)+(min(w.y,6.)-3.9)*4.,-20.,deepX(p)); // had it broken when it went over this spot?
    if(d<2.){ float q=min(d+3.,0.)+(n1-.5)*9.; cov=max(cov,smoothstep(-2.,6.,z0+rag*5.)*(.58*exp(min(q,0.)/6.5)+.42*exp(min(q,0.)/42.))*smoothstep(150.,60.,p.y-reef(p.x))); }
    d+=((n1-.5)*6.+1.3*sin(p.x*.33+w.z*5.+3.*n1))*smoothstep(5.,16.,b); float br=smoothstep(2.5,8.5,b+rag*2.5), life=mix(1.,.55,smoothstep(20.,95.,b)); float bf=smoothstep(5.0,2.4,d+rag*3.2)*smoothstep(-7.5*life,-.5,d+rag*5.5)*br; bore=max(bore,bf*mix(1.,.82,smoothstep(30.,110.,b))); edge=max(edge,br*smoothstep(4.6,2.6,d+rag*2.6)*smoothstep(.2,2.6,d));
    float thr=smoothstep(-3.5,1.5,b+rag)*smoothstep(12.,6.,b); lip=max(lip,thr*smoothstep(.55,.05,abs(d-mix(.4,2.3,smoothstep(0.,7.,b)))-mix(.12,1.35,smoothstep(-1.,6.,b))+rag*.35));
    lip=max(lip,.55*smoothstep(-15.,-3.,b)*smoothstep(3.,-1.,b)*smoothstep(.5,.1,abs(d-.2)+.35*n3));
    shade=max(shade,smoothstep(-1.,4.,b)*smoothstep(14.,6.,b)*smoothstep(1.5,3.4,d)*smoothstep(7.,4.2,d));
    plume=max(plume,smoothstep(-9.,5.,b+rag*7.)*smoothstep(26.,8.,b)*smoothstep(1.2,-.6,d)*smoothstep(-9.,-.5,d+rag*7.)*smoothstep(.30,.85,n3*.5+n2*.6));
    glow=max(glow,smoothstep(-40.,-2.,b)*smoothstep(9.,2.,b)*smoothstep(-.6,.5,d)*smoothstep(3.4,.8,d));
    d*=uS; ring=max(ring,w.w*smoothstep(1.15,.35,abs(d-5.4*uS-smoothstep(-20.,-90.,b)*6.))*smoothstep(46.,34.,abs(p.x-7.0))*smoothstep(5.,-2.,b)); }
  // surface: swell, wind texture, ripples
  float ds=1.-.55*smoothstep(90.,330.,dist); vec2 dh2=slope(p+vec2(.4,.7)*uTime,47.)*.09+slope(p*mat2(vec2(.8,.6),vec2(-.6,.8))+vec2(-.3,.5)*uTime,17.)*.12+slope(p*mat2(vec2(.92,-.39),vec2(.39,.92))+vec2(.1,-.3)*uTime,6.3)*.12; dh2*=ds*mix(.7,1.3,n1);
  vec3 Ng=normalize(vec3(-gx,1.,-gz)), N=normalize(vec3(-gx-dh2.x,1.,-gz-dh2.y));
  // colour of the water over reef, sand and depth
  float dpx=deepX(p), ins=smoothstep(-75.,55.,p.y-reef(p.x)*.55)*(1.-.75*dpx), rock=smoothstep(.34,.68,texture(tFoam,p/173.+.13).b*.62+texture(tFoam,p*mat2(vec2(.8,.6),vec2(-.6,.8))/47.+.5).b*.38+(n3-.5)*.10);
  vec3 L0=uSun; float nl=max(dot(N,L0),0.); vec3 sun=uSunCol*uSunI; vec3 deep=uDeep*vec3(.55,.92,1.30), shal=uScat*vec3(.50,1.0,1.18);
  vec3 body=mix(deep,shal,clamp(.13+.50*ins+.10*(n1-.5),0.,1.)); body=mix(body,uScat*vec3(1.35,1.65,1.42),(1.-rock)*smoothstep(.35,1.,ins)*.44); body*=1.-.40*rock*smoothstep(.1,.8,ins);
  vec3 col=body*(uAmb*1.15+sun*.24*(.55+.6*nl));
  float tilt=dot(vec2(gx,gz)+dh2*.8,vec2(.12,1.)); col*=clamp(1.+tilt*mix(.95,1.25,smoothstep(-120.,-20.,p.y)),.42,1.45);           // faces that lean to the beach show the deep water, the backs show the light one
  col+=uScat*vec3(1.2,1.7,1.5)*(uAmb*.55+sun*.13)*glow*.85;                  // light through the top of the wave
  float ao=1.-.45*shade; col*=ao;
  // reflection: little looking down, a lot far out and on the backs of the waves
  vec3 R=reflect(-V,N); R.y=abs(R.y)+.02; float nv=max(dot(N,V),0.), f=.022+.93*pow(1.-nv,5.); col=mix(col,skyAt(normalize(R),5.2),f*ao*.9);
  vec3 H=normalize(L0+V); float nh=max(dot(N,H),0.); col+=sun*pow(nh,170.)*mix(.07,1.5,smoothstep(.1,-.3,L0.z))*(1.-.8*shade)*smoothstep(.0,.5,V.y);
  // foam: milky water and streaks drawn out behind each wave, lace as it thins, then the lip and the whitewater
  float l1=texture(tFoam,p/21.).r, l2=texture(tFoam,p*mat2(vec2(.8,.6),vec2(-.6,.8))/8.3+.37).r, l3=texture(tFoam,p/3.4+.11).r, bub=texture(tFoam,p/1.9).g;
  float st=texture(tFoam,vec2(p.x/7.7+n2*.12,p.y/33.)).b*.55+texture(tFoam,vec2(p.x/2.9+n2*.2,p.y/17.+.4)).b*.45; float L=max(l1*.62+l2*.42,l2*.55+l3*.42);
  float c1=clamp(cov*(.35+.85*n1+.35*n2),0.,1.); float soft=smoothstep(.74-c1*.62,1.16-c1*.62,st*.72+L*.38), lace=smoothstep(1.-c1*1.02,1.34-c1*1.02,L+.08); float wash=clamp(max(soft*smoothstep(.12,.75,cov),lace*smoothstep(.03,.14,cov)*.85),0.,1.);
  float milk=clamp(cov*1.05*(.45+.8*st),0.,1.); col=mix(col,uTurq*mix(uScat*vec3(1.6,2.4,2.2),vec3(.42,.70,.68),.34)*(uAmb*.95+sun*.24),milk*.72);
  float lum=texture(tFoam,p/6.1+vec2(0.,.03)*uTime+n1*.35).b*.28+texture(tFoam,p*mat2(vec2(.6,.8),vec2(-.8,.6))/2.3+.2).b*.22+bub*.14+n2*.20+n1*.16; vec2 e=vec2(.45,0.); mat2 Q=mat2(vec2(.6,.8),vec2(-.8,.6)); vec2 fg=vec2(texture(tFoam,(p+e)/6.1).b-texture(tFoam,(p-e)/6.1).b,texture(tFoam,(p+e.yx)/6.1).b-texture(tFoam,(p-e.yx)/6.1).b)*mix(.05,1.0,n1)+vec2(texture(tFoam,(p+e*.5)*Q/2.3+.2).b-texture(tFoam,(p-e*.5)*Q/2.3+.2).b,texture(tFoam,(p+e.yx*.5)*Q/2.3+.2).b-texture(tFoam,(p-e.yx*.5)*Q/2.3+.2).b)*.75;
  vec3 Nf=normalize(vec3(-gx*.8-fg.x,1.,-gz*.8-fg.y)); float wrap=clamp((dot(Nf,L0)+.3)/1.3,0.,1.); vec3 white=vec3(.93,.96,.97)*(uAmb*(.72+.30*lum)+sun*.33*wrap*(.74+.5*lum));
  col=mix(col,white*mix(.80,.96,cov),wash*mix(.62,.92,cov)); float bo=clamp(max(bore,edge*.9),0.,1.); col=mix(col,white*mix(.84,1.04,smoothstep(.25,.7,lum)),bo); col=mix(col,white*1.05,clamp(lip,0.,1.)); col=mix(col,white,plume*.42);
  float hz=1.-exp(-pow(dist*.00082,1.5)); vec3 hd=normalize(vec3(-V.x,.012,-V.z)); col=mix(col,skyAt(hd,3.),hz);
  col=mix(col,vec3(1.,.20,.028)*1.5,ring*.85);
  ALBEDO=linear_out(max(col,vec3(0.))); }
