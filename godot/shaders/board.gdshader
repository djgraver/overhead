// The surfboard.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled;

#include "output.gdshaderinc"

uniform vec3 uAccent;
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
varying vec3 vC;
varying vec3 vR;

void vertex(){ vec4 p=MODEL_MATRIX*vec4(VERTEX,1.); vP=p.xyz; vN=mat3(MODEL_MATRIX)*NORMAL; vC=vec3(UV,UV2.x); vR=VERTEX; POSITION=PROJECTION_MATRIX*VIEW_MATRIX*p; }

vec3 skyL(vec3 d,float l){ return textureLod(tSky,vec2(atan(d.z,d.x)/6.2831853+.5,asin(clamp(d.y,-1.,1.))/3.14159265+.5),max(l-2.,0.)).rgb; }
vec3 shine(vec3 alb,vec3 N,vec3 P,float gloss,float ao){ vec3 V=normalize(uCam-P); float nl=dot(N,uSun); float s=1.-uShade;
  vec3 amb=mix(uScat*1.9+uAmb*.10,uAmb*1.05,N.y*.5+.5); amb=mix(amb,uAmb*vec3(.42,.62,.60),uTube*.6);
  vec3 c=alb*(amb*ao+uSunCol*uSunI*.34*clamp((nl+.12)/1.12,0.,1.)*s);
  vec3 R=reflect(-V,N); float nv=dot(N,V), f=.028+.6*pow(1.-max(nv,0.),5.)*smoothstep(-.2,.15,nv)*mix(.35,1.,smoothstep(.1,.6,gloss)); vec3 env=skyL(normalize(vec3(R.x,abs(R.y)+.02,R.z)),mix(6.5,4.,gloss))*mix(.25,1.,smoothstep(-.3,.4,R.y)); env=mix(env,uAmb*.4,uTube*.6);
  c+=env*f*gloss*ao; vec3 H=normalize(V+uSun); c+=uSunCol*uSunI*pow(max(dot(N,H),0.),mix(10.,90.,gloss))*gloss*.55*max(nl,0.)*s; return c; }

      float edge(float d){ return smoothstep(.0022,-.0022,d); }
      void fragment(){ vec3 N=normalize(vN); if(dot(N,uCam-vP)<0.) N=-N; float X=vC.x*71., x=vR.x/.0254, ax=abs(x); vec3 c=vec3(.80,.80,.775); float gl=.8;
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
        ALBEDO=linear_out(shine(c,N,vP,gl,1.)); }
