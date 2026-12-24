// The surfer: skin, wetsuit, hair and eyes.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled;

#include "output.gdshaderinc"

uniform float uEyes;
uniform vec4 uBones[96];
uniform sampler2D tSkin : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D tHair : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D tEye : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 uAccent;
uniform float uVest;
uniform vec3 uSun;
uniform vec3 uSunCol;
uniform vec3 uAmb;
uniform vec3 uScat;
uniform vec3 uCam;
uniform vec3 uHaze;
uniform float uSunI;
uniform float uShade;
uniform float uTube;
uniform sampler2D tSky : repeat_enable, filter_linear_mipmap; // a quarter size copy of the sky, so level 0 here is level 2 of the full one

varying vec3 vP;
varying vec3 vN;
varying vec3 vR;
varying vec3 vRn;
varying vec2 vUv;
varying flat float vM;

void vertex(){ vec4 a=vec4(0.),b=vec4(0.),c=vec4(0.); for(int i=0;i<4;i++){ int k=int(CUSTOM0[i]*255.+.5)*3; a+=uBones[k]*CUSTOM1[i]; b+=uBones[k+1]*CUSTOM1[i]; c+=uBones[k+2]*CUSTOM1[i]; k=int(CUSTOM2[i]*255.+.5)*3; a+=uBones[k]*CUSTOM3[i]; b+=uBones[k+1]*CUSTOM3[i]; c+=uBones[k+2]*CUSTOM3[i]; } vec4 p=vec4(VERTEX,1.); vP=vec3(dot(a,p),dot(b,p),dot(c,p)); vN=vec3(dot(a.xyz,NORMAL),dot(b.xyz,NORMAL),dot(c.xyz,NORMAL)); vR=VERTEX; vRn=NORMAL; vUv=UV; vM=UV2.x; POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(vP,1.); if(uEyes>.5&&VERTEX.y>1.44&&abs(VERTEX.x)<.2) POSITION=vec4(0.,0.,-9.,1.); }

vec3 skyL(vec3 d,float l){ return textureLod(tSky,vec2(atan(d.z,d.x)/6.2831853+.5,asin(clamp(d.y,-1.,1.))/3.14159265+.5),max(l-2.,0.)).rgb; }
vec3 shine(vec3 alb,vec3 N,vec3 P,float gloss,float ao){ vec3 V=normalize(uCam-P); float nl=dot(N,uSun); float s=1.-uShade;
  vec3 amb=mix(uScat*1.9+uAmb*.10,uAmb*1.05,N.y*.5+.5); amb=mix(amb,uAmb*vec3(.42,.62,.60),uTube*.6);
  vec3 c=alb*(amb*ao+uSunCol*uSunI*.34*clamp((nl+.12)/1.12,0.,1.)*s);
  vec3 R=reflect(-V,N); float nv=dot(N,V), f=.028+.6*pow(1.-max(nv,0.),5.)*smoothstep(-.2,.15,nv)*mix(.35,1.,smoothstep(.1,.6,gloss)); vec3 env=skyL(normalize(vec3(R.x,abs(R.y)+.02,R.z)),mix(6.5,4.,gloss))*mix(.25,1.,smoothstep(-.3,.4,R.y)); env=mix(env,uAmb*.4,uTube*.6);
  c+=env*f*gloss*ao; vec3 H=normalize(V+uSun); c+=uSunCol*uSunI*pow(max(dot(N,H),0.),mix(10.,90.,gloss))*gloss*.55*max(nl,0.)*s; return c; }

      float edge(float a,float w){ return smoothstep(-w,w,a); }
      void fragment(){ vec2 uv=vec2(vUv.x,1.-vUv.y); vec3 N=normalize(vN); vec3 V=normalize(uCam-vP); if(dot(N,V)<0.&&vM>.5) N=-N; float ao=1.; vec3 c; 
        if(vM>1.5){ c=pow(texture(tEye,uv).rgb,vec3(2.2)); ALBEDO=linear_out(shine(c,N,vP,.8,.75)); } else if(vM>.5){ vec4 h=texture(tHair,uv); float ha=clamp((h.a-.35)/max(fwidth(h.a),.02)+.5,0.,1.); if(ha<.5) discard; c=pow(h.rgb,vec3(2.2))*vec3(.30,.22,.16)+.004; ALBEDO=linear_out(shine(c,normalize(N+vec3(0.,.3,0.)),vP,.10+.22*smoothstep(.15,.5,h.g),.8)); } else {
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
        ALBEDO=linear_out(shine(c,N,vP,mix(.28,.17,suit),ao)); } }
