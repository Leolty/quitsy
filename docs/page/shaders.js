// The pictures, in GLSL. The same light as Sources/Shaders.swift and
// SceneShaders.swift.
const head = `#version 300 es
precision highp float;precision highp int;precision highp sampler2DArray;
struct Bone{vec4 c,r,x,y,z,lag;};                            // c.w fur, r.w kind, lag.w lid
layout(std140) uniform Bones{Bone bones[36];};
layout(std140) uniform Frame{vec4 key,rim,cam,up,place,view,gaze,tint;} f;   // cam.w light, up.w elder, place: origin, scale, z
layout(std140) uniform Room{vec4 view,light,marks,pencil,shot;} r;   // points, px/pt, time | hour, top, floor | mix a, mix b
float sq(float x){return x*x;}
float sat(float x){return clamp(x,0.,1.);}
float ss(float a,float b,float x){float t=sat((x-a)/(b-a));return t*t*(3.-2.*t);}
vec3 hex(int c){return vec3(c>>16,(c>>8)&255,c&255)/255.;}
float hash(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
vec4 paper(vec3 p){return vec4(p.x/r.view.x*2.-1.,1.-p.y/r.view.y*2.,-p.z/2000.,1);}
`;
const furry = `
#define COUNT 36
const float unit=1./16000.;
vec3 inv(Bone b,vec3 p){return vec3(dot(p,b.x.xyz),dot(p,b.y.xyz),dot(p,b.z.xyz));}
vec3 outw(Bone b,vec3 p){return b.x.xyz*p.x+b.y.xyz*p.y+b.z.xyz*p.z;}
float occlude(vec3 point,vec3 dir,int skip,float soft){
  float light=1.;
  for(int i=0;i<COUNT;i++){
    if(i==skip)continue;
    Bone b=bones[i];
    vec3 p=inv(b,point-b.c.xyz)/b.r.xyz,v=inv(b,dir)/b.r.xyz;
    float t=-dot(p,v)/dot(v,v);
    if(t<0.)continue;
    float w=.04+t*soft,rad=min(b.r.x,min(b.r.y,b.r.z)),d=(length(p+v*t)-1.)*rad-b.c.w*.34;
    light*=1.-ss(w,-w,d)*ss(0.,.115,t);
  }
  return light;
}
float openness(vec3 point,int skip,float ground){
  float ao=1.;
  for(int i=0;i<COUNT;i++){
    if(i==skip)continue;
    Bone b=bones[i];vec3 v=point-b.c.xyz;
    if(dot(v,v)>2.75)continue;
    float d=(length(inv(b,v)/b.r.xyz)-1.)*min(b.r.x,min(b.r.y,b.r.z))-b.c.w*.45;
    ao*=1.-.72*sq(sat(1.-d/.35));
  }
  return max(.06,ao)*mix(1.,.34+.66*ss(-.02,.21,point.y),ground);
}
vec3 illuminate(vec3 coat,vec3 n,vec3 tangent,vec3 lit,float sheen){
  float front=ss(-.6,1.,dot(n,f.key.xyz)),back=ss(-.34,1.,dot(n,f.rim.xyz));
  float glint=1.-sq(dot(tangent,normalize(f.key.xyz+f.cam.xyz))),edge=1.-sq(dot(tangent,normalize(f.rim.xyz+f.cam.xyz)));
  vec3 fill=vec3(.438,.451,.52)*((.76+.27*n.y)*(.36+.64*lit.x)),sun=vec3(.704,.674,.628)*(front*lit.y),bounce=vec3(.50,.41,.302)*(lit.z*back);
  vec3 gloss=(vec3(.115,.105,.095)*(lit.y*front*sq(sq(glint)))+vec3(.30,.261,.196)*(lit.z*back*edge))*sheen;
  if(f.cam.w==1.){fill*=vec3(.96,.83,.89);sun*=vec3(1.24,1.03,.773);bounce*=vec3(1.55,1.16,.95);gloss*=vec3(1.38,1.09,.82);}
  else if(f.cam.w==2.){fill*=vec3(.48,.59,.92);sun*=vec3(1.5,1.03,.64);bounce*=vec3(.34,.71,1.5);gloss*=vec3(.84,.77,.76);}
  return coat*(fill+sun+bounce)+gloss;
}
vec3 film(vec3 c){return mix(c,.68+.32*(1.-exp(-3.125*(c-.68))),step(.68,c));}
float shut(Bone b,vec2 u){float h=sat(1.-b.lag.w*1.11),seam=-.073+.29*u.x*u.x;return b.lag.w<.02 ? -1. : max(u.y-(seam+1.40*h),seam-1.33*h-u.y);}
vec4 project(vec3 p){
  vec2 s=f.place.xy+f.place.z*vec2(p.x,-dot(p,f.up.xyz));float z=f.place.w+f.place.z*dot(p,f.cam.xyz);
  return vec4(s.x/f.view.x*2.-1.,1.-s.y/f.view.y*2.,-z/2000.,1);
}`;
const strand = `layout(location=0) in vec4 root;layout(location=1) in vec4 p1;layout(location=2) in vec4 p2;layout(location=3) in vec4 p3;layout(location=4) in vec4 p4;layout(location=5) in vec4 dye;`;

export const programs = {
  // One light calculation for each hair, kept in a small picture.
  groom: [head + furry + strand + `
uniform vec2 sheetSize;flat out vec4 lit;
void main(){
  int id=int(dye.w);Bone b=bones[id];
  float i=float(gl_VertexID);
  gl_Position=vec4((mod(i,sheetSize.x)+.5)/sheetSize.x*2.-1.,(floor(i/sheetSize.x)+.5)/sheetSize.y*2.-1.,0,1);gl_PointSize=1.;
  vec3 u=root.xyz*unit,n=normalize(outw(b,u/b.r.xyz)),p=b.c.xyz+outw(b,u*b.r.xyz);
  if(dot(n,f.cam.xyz)<(p2.w*unit<.5 ? -.18:-.5)||(b.r.w==6.&&shut(b,u.xy)<0.)){lit=vec4(0);return;}
  vec3 tip=outw(b,p3.xyz*unit),mid=outw(b,p1.xyz*unit),a=p+tip*.5;
  vec3 l=vec3(openness(a,id,f.gaze.w),occlude(a,f.key.xyz,id,.47),occlude(a,f.rim.xyz,id,.27));
  vec3 tint=dye.xyz*unit,c=illuminate(tint,n,normalize(tip-mid),l,p1.w*unit);
  float layer=p3.w*unit;
  if(b.r.w==1.&&b.r.x>.3)c=c*.93+tint*.05;
  if(layer>1.5)c=mix(c,tint*f.tint.xyz,.40);
  lit=vec4(film(c)*f.tint.w/1.3,1);
}`, `flat in vec4 lit;out vec4 o;void main(){o=lit;}`],

  hair: [head + furry + strand + `
uniform sampler2D lights;uniform int first,segments;out vec4 color;
vec3 bit(int k){return k==0 ? vec3(0):(k==1 ? p1.xyz:k==2 ? p2.xyz:k==3 ? p3.xyz:p4.xyz)*unit;}
void main(){
  int n=first+gl_InstanceID,w=textureSize(lights,0).x;
  vec4 c0=texelFetch(lights,ivec2(n%w,n/w),0);
  if(c0.w<.5){gl_Position=vec4(2,2,2,1);color=vec4(0);return;}
  Bone b=bones[int(dye.w)];
  int step_=4/segments,k=gl_VertexID/2*step_;float t=float(k)*.25;
  vec3 u=root.xyz*unit,next=bit(min(4,k+step_)),before=bit(max(0,k-step_));
  // Hair trails behind a moving body and settles just after it does.
  float l=min(1.,p2.w*unit*7.);
  vec3 p=b.c.xyz+outw(b,u*b.r.xyz)+outw(b,bit(k))-b.lag.xyz*(t*t*l);
  if(f.gaze.w>.5)p.y=max(p.y,.004);
  vec3 d=outw(b,next-before)-b.lag.xyz*(.5*t*l);
  vec2 dir=vec2(d.x,-dot(d,f.up.xyz));dir/=max(1e-5,length(dir));
  float radius=root.w*unit*.01*(1.-.85*t*t)*f.place.z,px=radius*f.view.z,wide=max(px,.36);
  vec4 q=project(p);
  q.xy+=vec2(-dir.y,-dir.x)*(k==4 ? 0.:(gl_VertexID&1)==1 ? 1.:-1.)*wide/f.view.z/f.view.xy*2.;
  gl_Position=q;color=vec4(c0.rgb*1.3*mix(.55,1.09,ss(0.,.9,t)),sat(px/wide));
}`, `in vec4 color;out vec4 o;void main(){o=color;}`],

  skin: [head + furry + `
layout(location=0) in vec4 ball;layout(location=1) in vec4 paint;
out vec3 vn,vu,tint;out float ao,key;flat out int id;
void main(){
  id=int(ball.w);Bone b=bones[id];vec3 u=ball.xyz,p=b.c.xyz+outw(b,u*b.r.xyz);
  gl_Position=project(p);vu=u;vn=normalize(outw(b,u/b.r.xyz));tint=paint.rgb;
  bool glass=b.r.w>=6.;ao=glass ? 1.:openness(p,id,f.gaze.w);key=glass ? 1.:occlude(p,f.key.xyz,id,.47);
}`, furry + `
in vec3 vn,vu,tint;in float ao,key;flat in int id;out vec4 o;
vec3 glass(vec3 n,bool small,float grown){
  float x=n.x,y=dot(n,f.up.xyz),z=sat(dot(n,f.cam.xyz)),R=length(vec2(x,y));int light=int(f.cam.w);
  vec3 c=hex(0x060408)+vec3(.016,.012,.008)*(1.-z);
  c+=hex(0x875622)*exp(-sq((R-.861)/.045))*ss(.38,.99,-.68*x-.74*y);
  c+=hex(0x181421)*ss(.09,.92,y);
  float curve=y+.29-.226*x*x,room=ss(-.10,.17,curve),deep=exp(-sq((R-.752)/.132))*(.44-.37*y);
  c+=hex(0x622f14)*deep+hex(0x594342)*(.27*(1.-room)*ss(.99,.29,R));
  c+=hex(0x826451)*(.10*exp(-sq(curve/.046))*ss(.93,.56,R));
  float s=x-.44+.31*y*y,v1=y-.34+.23*x*x,pane=ss(.47,.32,abs(s))*ss(.48,.33,abs(v1))*(1.-.81*exp(-sq((s+.24)/.039)))*(1.-.7*exp(-sq((v1-.12)/.052)));
  if(light==2)c+=hex(0xffb759)*(.29*exp(-sq((x+.36)/.27)-sq((y-.264)/.192)));
  else c+=hex(light==1 ? 0xf2b26d:0xb0cbe3)*(.144*pane);
  c+=hex(0x383334)*(exp(-sq((x+.43)*2.45)-sq((y+.408)*3.45))*ss(1.,.71,R));
  c+=hex(0x211712)*(ss(.71,.97,R)*ss(0.,.72,-x+.27*y));
  c+=vec3(.072,.066,.057)*exp(-sq((x+.667)*13.)-sq((y+.385)*7.));
  c*=1.-.45*grown*ss(.36,.78,y);
  float u=x-(light==1 ? .48:light==2 ? -.37:.335)-f.gaze.x,v=y-(light==2 ? .267:.246)-f.gaze.y;
  float d=sqrt(sq((u-v)*.707/.182)+sq(((v+u)*.707+.232*sq(u-v))/.145));
  d*=(light==2 ? 1.11:1.)*(small ? .81:1.);
  c+=hex(0xffebc8)*(.148*exp(-d*d*.53));
  return mix(c,hex(light==0 ? 0xfff4e3:0xffdda1),ss(1.176,.79,d)*(.98-.23*d*d+.28*v));
}
void main(){
  Bone b=bones[id];int kind=int(b.r.w);vec3 n=normalize(vn);
  if(kind==7){o=vec4(glass(n,true,0.),1);return;}
  if(kind==6){
    vec2 u=vu.xy;float w=shut(b,u);
    vec3 g=glass(n,false,f.up.w)*(1.-.35*ss(-.35,.0,w)*step(.02,b.lag.w)),lid=tint*(.55+.30*dot(n,f.key.xyz))*f.tint.xyz*f.tint.w;
    lid*=1.-.72*ss(.8,1.,b.lag.w)*exp(-sq((u.y+.073-.29*u.x*u.x)/.05))*ss(.95,.7,abs(u.x));
    o=vec4(mix(g,lid,ss(-.02,.02,w)),1);return;
  }
  // The belly is bare where it nearly touches the wood, and in its own shadow.
  float belly=1.-.8*f.gaze.w*ss(-.3,-.85,n.y);
  o=vec4(film(tint*(.50+.30*dot(n,f.key.xyz)*key)*(.45+.55*ao)*belly*f.tint.xyz*f.tint.w*.86),1);
}`],

  // The wall, with pencil marks on the plaster. shot: which part of the picture.
  wall: [head + `out vec2 uv,at;void main(){vec2 p=vec2((gl_VertexID&1)==1 ? 3.:-1.,(gl_VertexID&2)==2 ? -3.:1.);gl_Position=vec4(p,.999,1);at=vec2(p.x*.5+.5,.5-p.y*.5);uv=r.shot.xy+at*r.shot.zw;}`, `
in vec2 uv,at;out vec4 o;uniform sampler2D wall,now,old;
void main(){
  vec3 c=texture(wall,uv).rgb;float a=texture(now,at).r*r.marks.x+texture(old,at).r*r.marks.y;
  // Graphite catches on the plaster, so a line is never quite even.
  a*=.72+.5*hash(floor(gl_FragCoord.xy*.5));
  o=vec4(mix(c,r.pencil.rgb,min(a,1.)*r.pencil.a)+(hash(gl_FragCoord.xy)-.5)/170.,1);
}`],

  silk: [head + `
layout(location=0) in vec4 a;layout(location=1) in vec4 b;layout(location=2) in vec4 k;layout(location=3) in vec4 way;
out float s,d,wide,alpha,x;flat out vec4 vk;out vec3 dir;
void main(){
  bool end=(gl_VertexID&2)==2;float side=(gl_VertexID&1)==1 ? 1.:-1.,w=a.w+1.2;vec2 t=end ? way.zw:way.xy;vec3 p=end ? b.xyz:a.xyz;
  p.xy+=vec2(-t.y,t.x)*side*w;gl_Position=paper(p);
  s=end ? k.y:k.x;d=side*w;wide=a.w;vk=k;alpha=b.w;dir=normalize(b.xyz-a.xyz+1e-5);x=p.x/r.view.x;
}`, `
in float s,d,wide,alpha,x;flat in vec4 vk;in vec3 dir;out vec4 o;
float grain(float x){float i=floor(x),t=fract(x);t=t*t*(3.-2.*t);return mix(hash(vec2(i,1.7)),hash(vec2(i+1.,1.7)),t);}
void main(){
  int hour=int(r.light.x);
  if(vk.w==1.){o=vec4(0,0,0,exp(-sq(d/max(.6,wide*.62)))*alpha);return;}
  if(vk.w==2.){
    // A drop of light on its way up the thread.
    float t=s/vk.z,a=sat((exp(-sq(d/1.15))+.42*exp(-sq(d/(wide*.5))))*exp(-t*t*(t<0. ? 9.:2.6))*alpha);
    o=vec4((hour==2 ? vec3(1,.93,.80):vec3(1,.985,.90))*a,a);return;
  }
  // Two or three drawn filaments that show only where they turn to the light.
  float many=wide/3.,px=1./r.view.z,ph=vk.z,w1=1.1*many*sin(s*.031+ph*1.7+1.),w2=1.5*many*sin(s*.023+ph*2.3+2.),core=.27+.05*many;
  float f0=1.-smoothstep(core-px*.5,core+px*.75,abs(d)),f1=1.-smoothstep(0.,px*1.05,abs(d-w1)),f2=1.-smoothstep(0.,px*1.05,abs(d+w2));
  float along=dot(dir,normalize(normalize(vec3(-.52,-.55,.62))+vec3(0,0,1))),shine=pow(sat(1.-along*along),3.),slide=s*.021+ph*3.+dir.x*9.;
  float g0=pow(grain(slide),2.6),g1=pow(grain(slide*1.9+4.),4.);
  float body=f0*(.40+.75*g0*shine)+f1*(.14+.75*g1*shine)+f2*(many>1.05 ? .22+.5*g0*shine:.07+.4*g1*g0),halo=exp(-sq(d/max(1.1,wide*.52)))*(.035+.16*g0*shine),a=sat((body+halo)*alpha);
  vec3 c=hour==0 ? mix(vec3(.93,.96,.97),vec3(1),g0):hour==1 ? mix(vec3(1,.90,.74),vec3(1,.98,.92),g0):mix(mix(vec3(.74,.79,.98),vec3(1,.80,.56),ss(.30,.85,x)),vec3(1,.97,.93),.45*g0);
  o=vec4(c*a,a);
}`],

  icon: [head + `
layout(location=0) in vec4 at;layout(location=1) in vec4 turn;layout(location=2) in vec4 more;
out vec2 uv,pt;flat out vec4 vt,vm;flat out float size;
void main(){
  vec2 q=vec2((gl_VertexID&1)==1 ? .5:-.5,(gl_VertexID&2)==2 ? .5:-.5);float a=turn.x,t=turn.y,deep=-more.x*.62*at.w/46.;
  vec3 p=vec3(q.x*at.w*cos(t)+deep*sin(t),q.y*at.w,-q.x*at.w*sin(t)+deep*cos(t));p.xy*=1.+p.z/360.;
  vec3 w=vec3(at.xy+vec2(p.x*cos(a)-p.y*sin(a),p.x*sin(a)+p.y*cos(a)),at.z+p.z*.5);
  gl_Position=paper(w);uv=q+.5;vt=turn;vm=more;pt=w.xy;size=at.w;
}`, `
in vec2 uv,pt;flat in vec4 vt,vm;flat in float size;out vec4 o;uniform sampler2DArray art;
void main(){
  vec4 c=texture(art,vec3(uv,vm.z));float dust=vt.z;
  if((vm.w>0.&&pt.y>vm.w)||c.a<.02)discard;
  vec3 rgb=c.rgb/max(c.a,.01);int hour=int(r.light.x);
  if(vm.x>0.)rgb=rgb*.42+.05;
  else{
    // Dust greys the colours first, then lies along the top edge and thins out below, in uneven drifts.
    rgb=mix(rgb,vec3(dot(rgb,vec3(.3,.59,.11)))*.80+vec3(.150,.138,.118),min(1.,dust*1.5)*.74);
    float n=hash(floor(uv*size*2.)),x=uv.x*6.+vm.z*1.7,drift=.10*sin(x)+.05*sin(x*2.3+1.),t=vt.y,band=(uv.x*.8+uv.y*.6-.72+t*1.7)/.17;
    float lie=(.55*ss(.62,.04,uv.y+drift)+.45*ss(.24,.03,uv.y+drift*.6))*min(1.,.35+dust)*step(.001,dust);
    rgb=mix(rgb,vec3(.74,.70,.625),lie*(.74+.20*n));rgb*=1.-.30*abs(t)+.16*t;
    rgb+=(vm.x<0. ? 0.:.30)*exp(-band*band)*sat(abs(t)*2.2)*(1.-.8*dust);rgb*=1.04-.10*uv.y;
  }
  if(hour==1)rgb*=vec3(1.02,.95,.87);
  if(hour==2)rgb*=mix(vec3(.76,.79,.93),vec3(1.,.90,.80),ss(.25,.85,pt.x/r.view.x));
  rgb=mix(rgb,vec3(dot(rgb,vec3(.3,.59,.11))),.75*max(0.,-vm.y))*(1.+.10*max(0.,vm.y)-.48*max(0.,-vm.y));o=vec4(rgb,1)*c.a*vt.w;
}`],

  shade: [head + `
layout(location=0) in vec4 at;layout(location=1) in vec4 turn;layout(location=2) in vec4 more;
out vec2 vq,pt;flat out vec3 z;
void main(){
  float big=at.w/46.,soft=2.6+at.w*.055,e=.5+soft*2.4/at.w,a=turn.x;vec2 q=vec2((gl_VertexID&1)==1 ? e:-e,(gl_VertexID&2)==2 ? e:-e)*at.w,l=vec2(q.x*cos(turn.y),q.y);
  pt=at.xy+vec2(l.x*cos(a)-l.y*sin(a),l.x*sin(a)+l.y*cos(a))+vec2(6.5,7.5)+at.w*vec2(.045,.05);
  gl_Position=paper(vec3(pt,-20));vq=q;z=vec3(at.w*.5,soft,turn.w);
}`, `
in vec2 vq,pt;flat in vec3 z;out vec4 o;
void main(){
  if(pt.y>r.light.z||pt.y<r.light.y)discard;
  float rad=z.x*.44;vec2 d=abs(vq)-(z.x*.96-rad);float dist=length(max(d,0.))+min(max(d.x,d.y),0.)-rad;int hour=int(r.light.x);
  o=vec4(0,0,0,ss(z.y*1.7,-z.y*1.7,dist)*z.z*(hour==2 ? .46:hour==1 ? .42:.34));
}`],

  // The shadow of something with a shape of its own.
  cast: [head + `
layout(location=0) in vec4 at;layout(location=1) in vec4 turn;layout(location=2) in vec4 more;
out vec2 uv,pt;flat out float slot,soft;
void main(){
  float a=turn.x;vec2 q=vec2((gl_VertexID&1)==1 ? .62:-.62,(gl_VertexID&2)==2 ? .62:-.62),l=vec2(q.x*cos(turn.y),q.y)*at.w;
  pt=at.xy+vec2(l.x*cos(a)-l.y*sin(a),l.x*sin(a)+l.y*cos(a))+vec2(5.,6.)+at.w*vec2(.028,.032);
  gl_Position=paper(vec3(pt,-20));uv=q+.5;slot=more.z;soft=(3.+at.w*.018)/at.w;
}`, `
in vec2 uv,pt;flat in float slot,soft;out vec4 o;uniform sampler2DArray art;
void main(){
  if(pt.y>r.light.z||pt.y<r.light.y)discard;
  float sum=0.,all=0.,lod=log2(float(textureSize(art,0).x)*soft*.55);int hour=int(r.light.x);
  for(int i=0;i<16;i++){float n=float(i)+.5,d=sqrt(n/16.),t=n*2.39996,w=1.-.55*d*d;vec2 p=uv+vec2(cos(t),sin(t))*d*soft*1.6;
    float inside=step(0.,min(min(p.x,p.y),min(1.-p.x,1.-p.y)));sum+=w*inside*textureLod(art,vec3(p,slot),lod).a;all+=w;}
  o=vec4(0,0,0,sum/all*(hour==2 ? .46:hour==1 ? .42:.36));
}`],

  // What the spider takes away from the light on the board and on the wall.
  under: [head + `uniform vec4 box;out vec2 pt;void main(){pt=vec2((gl_VertexID&1)==1 ? box.z:box.x,(gl_VertexID&2)==2 ? box.w:box.y);gl_Position=paper(vec3(pt,-10));}`, `
in vec2 pt;out vec4 o;uniform vec4 rise;uniform float ground;
void main(){
  if(ground<0.){
    if(pt.y>r.light.z||pt.y<r.light.y)discard;
    float d=1e3;
    for(int i=0;i<36;i++){
      vec3 c=bones[i].c.xyz;float rad=(bones[i].r.x+bones[i].r.y+bones[i].r.z)/3.;int k=int(bones[i].r.w);if(k==4||k==5)rad*=.9;
      vec2 p=f.place.xy+f.place.z*vec2(c.x,-dot(c,f.up.xyz))+rise.zw;float e=length(pt-p)-rad*f.place.z,h=sat(.5+.5*(d-e)/9.);
      d=mix(d,e,h)-9.*h*(1.-h);
    }
    o=vec4(0,0,0,ss(rise.x,-rise.x,d)*rise.y);return;
  }
  float x=(pt.x-f.place.x)/f.place.z,z=(pt.y-ground)/(f.place.z*.17),far=rise.x,w=1.+far*.9;
  float amb=exp(-sq((x+.05)/(1.75*w))-sq((z+.32)/(2.2*w))),shade=exp(-sq((x-.32)/(1.62*w))-sq((z+.30)/(1.7*w))),contact=exp(-sq(x/(1.30*w))-sq(z/(1.30*w))),near=0.;
  for(int i=0;i<36;i++){
    int k=int(bones[i].r.w);if(k!=5&&k!=4)continue;
    vec3 c=bones[i].c.xyz;near+=exp(-sq((x-c.x)/.25)-sq((z-c.z)/.42))*(k==5 ? .8:.07)*sat(1.-(c.y-.05)*1.6);
  }
  float keep=1.-sat(far),l=(1.-.34*amb*(.4+.6*keep))*(1.-.40*shade*(.3+.7*keep))*(1.-.80*contact*keep*keep)*(1.-.85*sat(near)*keep);
  l=mix(1.,l,ss(r.light.z,r.light.z+4.,pt.y));o=vec4(0,0,0,(1.-l)*rise.y);
}`],
};
for (const p of Object.values(programs)) p[1] = head + p[1];
