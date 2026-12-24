// The wave surface, shared by everything that has to sit on it. wave.gd has the same maths for the riding: change both together.
// x runs along the crest (the surfer travels +x), z = 0 is the crest line and +z points to shore, y is up. "s" is the distance behind the breaking point.
uniform highp sampler2D tA : repeat_disable, filter_nearest;
uniform highp sampler2D tB : repeat_disable, filter_nearest;
uniform highp sampler2D tC : repeat_disable, filter_nearest;
uniform highp sampler2D tS : repeat_disable, filter_nearest;
uniform highp sampler2D tL : repeat_disable, filter_nearest;
uniform float uXb;
uniform float uCt;
uniform float uXe;
uniform float uFade;
uniform float uTime;

// breaking point (world x), wave travel
const float NUf = 410.0; const int NUi = 410;
float wob(float x){ return 1.5*sin(x*.11+1.3)+.9*sin(x*.247+.5)+.28*sin(x*.9+2.)+.12*sin(x*2.1)+.06*sin(x*4.7); }
vec4 stageAt(float s){ float f=clamp((s-(-120.))/(240.)*1023.,0.,1023.-.001); int i=int(f); return mix(texelFetch(tS,ivec2(i,0),0),texelFetch(tS,ivec2(i+1,0),0),f-float(i)); }
vec4 rowMix(sampler2D t,int u,float r){ int j=int(r); return mix(texelFetch(t,ivec2(u,j),0),texelFetch(t,ivec2(u,j+1),0),r-float(j)); }
float labelAt(float s,int u){ float f=clamp((s-(-120.))/0.5,0.,480.-.001); int i=int(f); return mix(texelFetch(tL,ivec2(u,i),0).r,texelFetch(tL,ivec2(u,i+1),0).r,f-float(i)); }

float deepAt(float x){ return smoothstep(uXe,uXe+30.,x); }
struct Surf{ vec3 p; float label; float foam; float s; float row; float row2; float e; };
// long swells rolling in behind the wave and the broken-up water in front of it
float farSwell(float x,float z,float t){
  float zw=z-uCt*0.; float m=smoothstep(16.,60.,-z), f=smoothstep(14.,40.,z);
  float a=.85*pow(.5+.5*sin(z*.0785+.6*sin(x*.011)+1.1),2.4)*m;
  a+=(.16*sin(z*.21+x*.05+t*.5)+.10*sin(z*.34-x*.11+t*.7+1.))*(m+.55*f);
  a+=.10*sin(x*.31+z*.17+t*.9)*(m+f*.6);
  return a;
}

vec4 onePart(float s,float xw,int u,float k,out float label,out float row){ vec4 q=stageAt(s); row=q.x; float hs=q.z*(1.+.05*sin(xw*.07))*k; vec4 a=rowMix(tA,u,q.x); label=labelAt(s,u); return vec4(a.y*hs,a.x*(.55+.45*hs)+q.w,a.w,s); }
Surf surfAt(float xw,int u){
  Surf o; float s=uXb-xw+wob(xw); o.e=deepAt(xw); vec4 v=vec4(0.); float l=0.; o.row=0.; o.row2=0.; o.label=0.;
  if(o.e<1.) v=onePart(s,xw,u,1.,o.label,o.row);
  if(o.e>0.){ vec4 b=onePart(-9.-3.*log(1.+exp(min(60.,-(s+9.)/3.))),xw,u,(1.-.68*smoothstep(-6.,44.,s))*(1.-.42*uFade),l,o.row2); b.z=0.; v=mix(v,b,o.e); o.label=mix(o.label,l,o.e); }
  o.p=vec3(xw,v.x,v.y); o.foam=v.z; o.s=v.w;
  o.p.y+=farSwell(xw,o.p.z,uTime); return o; }
// the same blend for the other tables
vec4 tabAt(sampler2D t,int u,Surf s){ vec4 v=vec4(0.); if(s.e<1.) v=rowMix(t,u,s.row); if(s.e>0.) v=mix(v,rowMix(t,u,s.row2),s.e); return v; }

