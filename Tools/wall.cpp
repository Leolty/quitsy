// The empty place, light and all: a plaster wall, a beam and a board, traced
// once and kept as pictures. This is the only thing that isn't drawn live.
//
//   clang++ -std=c++17 -O3 -ffast-math Tools/wall.cpp -o wall
//   ./wall <hour 0-2> <pixels across> <samples> <out.ppm>        App/Wall
//   ./wall <hour 0-2> <pixels across> <samples> <out.ppm> wide   docs/page
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <thread>
#include <vector>
using namespace std;
struct V{float x=0,y=0,z=0;V operator+(V b)const{return{x+b.x,y+b.y,z+b.z};}V operator-(V b)const{return{x-b.x,y-b.y,z-b.z};}V operator*(float s)const{return{x*s,y*s,z*s};}V operator*(V b)const{return{x*b.x,y*b.y,z*b.z};}float dot(V b)const{return x*b.x+y*b.y+z*b.z;}float len()const{return sqrtf(dot(*this));}V norm()const{return *this*(1/max(1e-9f,len()));}V cross(V b)const{return{y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x};}};
static float sat(float x){return min(1.f,max(0.f,x));}static float sm(float a,float b,float x){float t=sat((x-a)/(b-a));return t*t*(3-2*t);}
static V mix(V a,V b,float t){return a+(b-a)*t;}
static V hex(int c){auto f=[](int v){return powf(v/255.f,2.2f);};return{f(c>>16),f((c>>8)&255),f(c&255)};}
struct Rng{uint32_t s;float operator()(){s+=0x9e3779b9u;uint32_t z=s;z=(z^(z>>16))*0x85ebca6bu;z=(z^(z>>13))*0xc2b2ae35u;z^=z>>16;return(z>>8)*(1.f/16777216);}};
static float rnd(int x,int y,int z){uint32_t h=x*374761393u+y*668265263u+z*2147483647u;h=(h^(h>>13))*1274126177u;return((h^(h>>16))&0xffffff)/16777216.f;}
static float noise(V p){int x=floorf(p.x),y=floorf(p.y),z=floorf(p.z);float u=p.x-x,v=p.y-y,w=p.z-z;u=u*u*(3-2*u);v=v*v*(3-2*v);w=w*w*(3-2*w);auto h=[&](int a,int b,int c){return rnd(x+a,y+b,z+c);};auto l=[](float a,float b,float t){return a+(b-a)*t;};return l(l(l(h(0,0,0),h(1,0,0),u),l(h(0,1,0),h(1,1,0),u),v),l(l(h(0,0,1),h(1,0,1),u),l(h(0,1,1),h(1,1,1),u),v),w);}
static float fbm(V p,int n){float a=.5f,s=0;for(int i=0;i<n;i++){s+=a*noise(p);p=p*2.03f+V{3.1f,1.7f,5.3f};a*=.5f;}return s;}
// one unit is 20 points; origin at the middle of the board's back edge
static const float A=.30f,CA=cosf(A),SA=sinf(A);
struct B{V c,r;float k;int m;};
static B box[2];static int hour;
static float bd(const B&b,V q){q=q-b.c;V d{fabsf(q.x)-b.r.x+b.k,fabsf(q.y)-b.r.y+b.k,fabsf(q.z)-b.r.z+b.k};V o{max(d.x,0.f),max(d.y,0.f),max(d.z,0.f)};return o.len()+min(max(d.x,max(d.y,d.z)),0.f)-b.k;}
static float field(V q,int&m){float a=q.z;m=0;for(int i=0;i<2;i++){float v=bd(box[i],q);if(i==0)v+=.05f*(noise(V{q.x*.35f,q.y*.8f,q.z*.8f})-.5f);if(v<a){a=v;m=i+1;}}return a;}
static bool march(V o,V d,float lim,float&t,int&m){for(int i=0;i<700&&t<lim;i++){float v=field(o+d*t,m);if(v<.002f)return true;t+=v*.94f;}return false;}
static V normal(V p){int m;const float e=.004f;float a=field(p,m);return V{field(p+V{e,0,0},m)-a,field(p+V{0,e,0},m)-a,field(p+V{0,0,e},m)-a}.norm();}
static float grain(V q,float s){// straight, quiet, quarter-sawn: no knots, no rings
    float w=q.y+q.z*.9f+.28f*fbm(V{q.x*.045f,(q.y+q.z)*.30f+s,1},2);
    float a=noise(V{q.x*.05f,w*3.1f+s,2}),b=noise(V{q.x*.16f,w*11.f+s,5}),f=noise(V{q.x*.8f,w*34.f+s,8});return .46f*a+.32f*b+.22f*f;}
static V albedo(int m,V q){
    if(m==0){float cloud=fbm(V{q.x*.16f,q.y*.21f,2},4),brush=noise(V{q.x*.9f+q.y*.5f,q.y*1.3f-q.x*.4f,7});return hex(hour==1?0xa89a86:hour==2?0x8d93a0:0x9aa79b)*(.80f+.34f*cloud+.07f*brush);}
    float g=grain(q,m*13.f);V a=hex(m==1?0x5b4a3f:0x5f4c40),b=hex(m==1?0x7f6a5a:0x8a7160);V w=mix(a,b,sat((g-.18f)*1.25f));return w;}
static V sun,sunC,sky,lampP{15.5f,13,7},lampC;
// The window behind us, and a branch in front of it.
static V winAt{5.4f,7.6f,0};static float winBig=1;
static float window(V q,V s){
    // It stands at an angle, so its light leans.
    V N=V{.36f,-.05f,1}.norm(),X=V{1,0,-.36f}.norm(),Y=N.cross(X)*1.f;V O=winAt+sun*30.f;
    float den=s.dot(N);if(den<.05f)return 0;float t=(O-q).dot(N)/den;V p=q+s*t-O;float x=p.dot(X),y=p.dot(Y)*(Y.y<0?-1.f:1.f);x+=y*.16f;x/=winBig;y/=winBig;
    if(fabsf(x)>7.2f||fabsf(y)>8.6f)return 0;
    if(fabsf(x)<.34f||fabsf(y-1.6f)<.30f)return 0;
    return 1;}
static V hemi(V n,Rng&r){float a=6.2831853f*r(),z=sqrtf(r()),s=sqrtf(max(0.f,1-z*z));V t=(fabsf(n.x)>.7f?V{0,1,0}:V{1,0,0}).cross(n).norm(),b=n.cross(t);return t*(cosf(a)*s)+b*(sinf(a)*s)+n*z;}
static V dome(V d){float side=sat(.42f-.40f*d.x+.42f*d.y);return sky*(.30f+1.15f*side)*(d.z>-.1f?1.f:.3f);}
static V trace(V o,V d,Rng&r,V&first){V T{1,1,1},L{};
    for(int b=0;b<4;b++){float t=b?.01f:0;int m;if(!march(o,d,140,t,m)){L=L+T*dome(d);break;}
        V p=o+d*t,n=normal(p);V c=albedo(m,p);
        if(m==0){auto h=[&](V q){return fbm(V{q.x*1.1f,q.y*1.1f,1},3)*.16f+noise(V{q.x*5.3f,q.y*4.1f,4})*.022f;};float e=.03f,a=h(p);n=(n+V{-(h(p+V{e,0,0})-a)/e,-(h(p+V{0,e,0})-a)/e,0}*.55f).norm();}
        else{float e=.02f;auto h=[&](V q){return grain(q,m*13.f)*.012f;};float a=h(p);n=(n+V{-(h(p+V{e,0,0})-a)/e,-(h(p+V{0,e,0})-a)/e,-(h(p+V{0,0,e})-a)/e}*.35f).norm();}
        if(b)T=T*c;else first=c;
        V q=p+n*.01f;V s=(sun+V{r()-.5f,r()-.5f,r()-.5f}*(hour==2?.075f:.052f)).norm();float w=n.dot(s);
        if(w>0){float g=window(q,s);if(g>0){float tt=.02f;int k;if(!march(q,s,40,tt,k)){L=L+T*sunC*(w*g);if(m&&b==0){V hv=(s-d).norm();L=L+sunC*(.05f*powf(max(0.f,n.dot(hv)),38)*g)*(1/max(.05f,c.y))*c;}}}}
        {V to=lampP+V{r()-.5f,r()-.5f,r()-.5f}*2.2f-q;float dd=to.len();V l=to*(1/dd);float lw=n.dot(l);if(lw>0&&lampC.x>0){float tt=.02f;int k;if(!march(q,l,dd-.1f,tt,k)||tt>=dd-.2f)L=L+T*lampC*(lw/(dd*dd+6));}}
        if(b==3)break;o=q;d=hemi(n,r);}
    return L;}
int main(int c,char**v){hour=atoi(v[1]);bool wide=c>5;int W=atoi(v[2]),S=atoi(v[3]);
    // in points: across, down, the board's back edge, the beam's lower edge, the board's top
    float PW=wide?2400:760,PH=wide?900:560,PY=wide?600:408,PB=wide?44:30,PT=wide?62:40;int H=W*PH/PW;
    // board: top band 40pt, face 112pt. beam: 30pt.
    float half=wide?70:30,deep=wide?11:6,depth=PT/20/SA;box[1]={{0,-deep,depth/2},{half,deep,depth/2},.30f,2};
    float top=((PY-PB)/20+2*SA)/CA+.2f;box[0]={{0,top+2.f-.2f,1.0f},{half,2.f,1.0f},.20f,1};
    if(wide){winAt={17,11.5f,0};winBig=1.45f;lampP={42,20,8};}
    if(hour==0){sun=V{-.50f,.36f,.80f}.norm();sunC=hex(0xfff0d8)*1.55f;sky=hex(0xeef0ee)*.86f;}
    if(hour==1){sun=V{-.60f,.27f,.80f}.norm();sunC=hex(0xffab66)*2.5f;sky=hex(0xe8c0a4)*.60f;lampC=hex(0xffb877)*26.f;}
    if(hour==2){sun=V{-.42f,.44f,.80f}.norm();sunC=hex(0x9db4e6)*.20f;sky=hex(0x8a86a6)*.17f;lampC=hex(0xffb066)*62.f;}
    V cam{0,SA,CA},up{0,CA,-SA};float k=W/(PW/20),y0=PY/PH*H;
    vector<V> im(W*H),al(W*H);atomic<int> row{0};int n=max(1u,thread::hardware_concurrency()-2);vector<thread> ts;
    for(int i=0;i<n;i++)ts.emplace_back([&]{for(int y;(y=row++)<H;)for(int x=0;x<W;x++){Rng r{uint32_t(y*W+x)*2654435761u};V a{},f{};for(int s=0;s<S;s++){V o=V{(x+r()-W*.5f)/k,0,0}+up*((y0-y-r())/k)+cam*60;V g;V l=trace(o,cam*-1,r,g);float m=max(l.x,max(l.y,l.z));if(m>4)l=l*(4/m);a=a+l;f=f+g;}im[y*W+x]=a*(1.f/S);al[y*W+x]=f*(1.f/S);}});for(auto&t:ts)t.join();
    // smooth the light, never the colour
    vector<V> t(W*H);for(int s=1;s<=4;s*=2){for(int y=0;y<H;y++)for(int x=0;x<W;x++){V p=im[y*W+x],a{};float w=0;const float g[]={.375f,.25f,.0625f};for(int j=-2;j<=2;j++)for(int i=-2;i<=2;i++){int X=min(W-1,max(0,x+i*s)),Y=min(H-1,max(0,y+j*s));V q=im[Y*W+X];float d=(q-p).len()/(p.len()+.03f);float e=g[abs(i)]*g[abs(j)]*expf(-d*d*22);a=a+q*e;w+=e;}t[y*W+x]=a*(1/w);}im.swap(t);}
    float ex=hour==0?.92f:hour==1?1.0f:1.9f;
    FILE*o=fopen(v[4],"wb");fprintf(o,"P6\n%d %d\n255\n",W,H);Rng dz{9};for(int i=0;i<W*H;i++){V p=im[i]*al[i]*ex;auto f=[&](float a){a=a*(2.51f*a+.03f)/(a*(2.43f*a+.59f)+.14f);return uint8_t(min(255.f,255*powf(sat(a),1/2.2f)+dz()));};uint8_t b[3]={f(p.x),f(p.y),f(p.z)};fwrite(b,1,3,o);}fclose(o);}
