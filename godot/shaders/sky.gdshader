// Sky, clouds, sun and the coastline, painted once into a panorama that also lights the water.
shader_type canvas_item;
render_mode unshaded;

uniform vec3 sun;
uniform vec3 sunCol;
uniform vec3 zen;
uniform vec3 hor;
uniform vec3 haze;
uniform vec3 cloudCol;
uniform vec3 land;
uniform float sunI;
uniform float cloud;

float h21(vec2 p){ vec3 q=fract(vec3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float vn(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h21(i),h21(i+vec2(1.,0.)),f.x),mix(h21(i+vec2(0.,1.)),h21(i+vec2(1.,1.)),f.x),f.y); }
float fbm(vec2 p){ float a=.5,s=0.; for(int i=0;i<6;i++){ s+=a*vn(p); p=mat2(vec2(1.6,1.2),vec2(-1.2,1.6))*p+3.1; a*=.5; } return s; }

void fragment(){
  float th=(UV.x-.5)*6.2831853, ph=(UV.y-.5)*3.14159265; vec3 d=vec3(cos(ph)*cos(th),sin(ph),cos(ph)*sin(th));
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
  COLOR=vec4(c,1.); }
