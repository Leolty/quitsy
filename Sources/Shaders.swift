// Compiled when the window is first opened. There is one room, one animal
// and one light, so there is no need for more than a page of this.
enum Shaders {
    static let source="""
    #include <metal_stdlib>
    using namespace metal;
    struct Bone {float4 c,r,x,y,z,lag;};      // c.w fur, r.w kind, lag.w lid
    struct Frame {
        float4 key,rim,cam,up;                // cam.w light, up.w elder
        float4 place;                         // origin in points, points per unit, z
        float4 view;                          // points, pixels per point
        float4 gaze;                          // x, y, time, ground
        float4 tint;                          // exposure
    };
    struct Strand {short4 root,p[4],tint;};
    struct Lit {half4 root,tip;};
    constant float unit=1./16000.;
    static float sq(float x){return x*x;}
    static float ss(float a,float b,float x){float t=saturate((x-a)/(b-a));return t*t*(3-2*t);}
    static float3 hex(uint c){return float3(c>>16,(c>>8)&255,c&255)/255.;}
    static float hash(float2 p){return fract(sin(dot(p,float2(12.9898,78.233)))*43758.5453);}
    static float3 inv(constant Bone &b,float3 p){return float3(dot(p,b.x.xyz),dot(p,b.y.xyz),dot(p,b.z.xyz));}
    static float3 out(constant Bone &b,float3 p){return b.x.xyz*p.x+b.y.xyz*p.y+b.z.xyz*p.z;}

    static float occlude(constant Bone *bones,float3 point,float3 dir,int skip,float soft){
        float light=1;
        for(int i=0;i<36;i++){
            if(i==skip)continue;
            constant Bone &b=bones[i];
            float3 p=inv(b,point-b.c.xyz)/b.r.xyz,v=inv(b,dir)/b.r.xyz;
            float t=-dot(p,v)/dot(v,v);
            if(t<0)continue;
            float w=.04+t*soft,rad=min(b.r.x,min(b.r.y,b.r.z));
            float d=(length(p+v*t)-1)*rad-b.c.w*.34;
            light*=1-ss(w,-w,d)*ss(0,.115,t);
        }
        return light;
    }
    static float openness(constant Bone *bones,float3 point,int skip,float ground){
        float ao=1;
        for(int i=0;i<36;i++){
            if(i==skip)continue;
            constant Bone &b=bones[i];
            float3 v=point-b.c.xyz;
            if(dot(v,v)>2.75)continue;
            float d=(length(inv(b,v)/b.r.xyz)-1)*min(b.r.x,min(b.r.y,b.r.z))-b.c.w*.45;
            ao*=1-.72*sq(saturate(1-d/.35));
        }
        return max(.06,ao)*mix(1.,.34+.66*ss(-.02,.21,point.y),ground);
    }
    static float3 illuminate(constant Frame &f,float3 coat,float3 n,float3 tangent,float3 lit,float sheen){
        float front=ss(-.6,1.,dot(n,f.key.xyz)),back=ss(-.34,1.,dot(n,f.rim.xyz));
        float glint=1-sq(dot(tangent,normalize(f.key.xyz+f.cam.xyz)));
        float edge=1-sq(dot(tangent,normalize(f.rim.xyz+f.cam.xyz)));
        float3 fill=float3(.438,.451,.52)*((.76+.27*n.y)*(.36+.64*lit.x));
        float3 sun=float3(.704,.674,.628)*(front*lit.y),bounce=float3(.50,.41,.302)*(lit.z*back);
        float3 gloss=(float3(.115,.105,.095)*(lit.y*front*sq(sq(glint)))+float3(.30,.261,.196)*(lit.z*back*edge))*sheen;
        if(f.cam.w==1){
            fill*=float3(.96,.83,.89);sun*=float3(1.24,1.03,.773);bounce*=float3(1.55,1.16,.95);gloss*=float3(1.38,1.09,.82);
        }else if(f.cam.w==2){
            fill*=float3(.48,.59,.92);sun*=float3(1.5,1.03,.64);bounce*=float3(.34,.71,1.5);gloss*=float3(.84,.77,.76);
        }
        return coat*(fill+sun+bounce)+gloss;
    }
    static float3 film(float3 c){return select(.68+.32*(1-exp(-3.125*(c-.68))),c,c<.68);}
    static float shut(constant Bone &b,float2 u){
        // Lids meet a little below the middle, in one soft line.
        float h=saturate(1.-b.lag.w*1.11),seam=-.073+.29*u.x*u.x;
        return b.lag.w<.02 ? -1. : max(u.y-(seam+1.40*h),seam-1.33*h-u.y);
    }

    // One light calculation for each hair.
    kernel void groom(const device Strand *hair [[buffer(0)]],device Lit *lit [[buffer(1)]],
                      constant Bone *bones [[buffer(2)]],constant Frame &f [[buffer(3)]],uint i [[thread_position_in_grid]]){
        Strand s=hair[i];
        int id=s.tint.w;
        constant Bone &b=bones[id];
        float3 u=float3(s.root.xyz)*unit;
        float3 n=normalize(out(b,u/b.r.xyz)),p=b.c.xyz+out(b,u*b.r.xyz);
        bool lid=b.r.w==6;
        // Short hair on the far side can't reach round to where it is seen.
        if(dot(n,f.cam.xyz)<(float(s.p[2].w)*unit<.5 ? -.18:-.5)||(lid&&shut(b,u.xy)<0)){lit[i]={half4(0),half4(0)};return;}
        float len=float(s.p[1].w)*unit;
        float3 tip=out(b,float3(s.p[3].xyz)*unit),mid=out(b,float3(s.p[1].xyz)*unit);
        float3 a=p+tip*.5;
        float3 l=float3(openness(bones,a,id,f.gaze.w),occlude(bones,a,f.key.xyz,id,.47),occlude(bones,a,f.rim.xyz,id,.27));
        float3 tint=float3(s.tint.xyz)*unit;
        float3 c=illuminate(f,tint,n,normalize(tip-mid),l,float(s.p[0].w)*unit);
        float layer=float(s.p[2].w)*unit;
        if(b.r.w==1&&b.r.x>.3)c=c*.93+tint*.05;
        if(layer>1.5)c=mix(c,tint*f.tint.xyz,.40);
        c=film(c)*f.tint.w;
        lit[i]={half4(half3(c*.55),1),half4(half3(c*1.09),1)};
    }

    struct Hair {float4 at [[position]];half4 color;};
    static float4 screen(constant Frame &f,float3 p){
        float2 s=f.place.xy+f.place.z*float2(p.x,-dot(p,f.up.xyz));
        float z=f.place.w+f.place.z*dot(p,f.cam.xyz);
        return float4(s.x/f.view.x*2-1,1-s.y/f.view.y*2,.5-z/4000.,1);
    }
    vertex Hair hairline(uint v [[vertex_id]],uint i [[instance_id]],const device Strand *hair [[buffer(0)]],
                         const device Lit *lit [[buffer(1)]],constant Bone *bones [[buffer(2)]],
                         constant Frame &f [[buffer(3)]],constant int &segments [[buffer(4)]]){
        Hair o;
        const device Strand &s=hair[i];
        half4 c0=lit[i].root;
        if(c0.w<.5h){o.at=float4(2,2,2,1);o.color=0;return o;}
        constant Bone &b=bones[int(s.tint.w)];
        int step=4/segments,k=int(v/2)*step;
        float t=k*.25;
        float3 u=float3(s.root.xyz)*unit;
        float3 root=out(b,u*b.r.xyz);
        float3 off=k==0 ? float3(0):float3(s.p[k-1].xyz)*unit;
        int m=min(4,k+step),l=max(0,k-step);
        float3 next=m==0 ? float3(0):float3(s.p[m-1].xyz)*unit,last=l==0 ? float3(0):float3(s.p[l-1].xyz)*unit;
        // Hair trails behind a moving body and settles just after it does.
        float len=float(s.p[1].w)*unit;
        float3 lag=b.lag.xyz*(t*t*min(1.,len*7.));
        float3 p=b.c.xyz+root+out(b,off)-lag;
        if(f.gaze.w>.5)p.y=max(p.y,.004);
        float3 d=out(b,next-last)-b.lag.xyz*(2*t*.25*min(1.,len*7.));
        float2 dir=float2(d.x,-dot(d,f.up.xyz));
        dir=dir/max(1e-5,length(dir));
        float radius=float(s.root.w)*unit*.01*(1-.85*t*t)*f.place.z;
        // Below half a pixel a hair gets fainter instead of thinner.
        float px=radius*f.view.z,wide=max(px,.36);
        float4 q=screen(f,p);
        q.xy+=float2(-dir.y,-dir.x)*(k==4 ? 0.:v&1 ? 1.:-1.)*wide/f.view.z/f.view.xy*2;
        o.at=q;
        half4 c=mix(c0,lit[i].tip,half(ss(0,.9,t)));
        o.color=half4(c.rgb,half(saturate(px/wide)));
        return o;
    }
    fragment half4 hairlight(Hair in [[stage_in]]){return in.color;}

    struct Skin {float4 at [[position]];float3 n,u;half3 tint;float ao,key;int kind [[flat]];int id [[flat]];};
    vertex Skin skin(uint v [[vertex_id]],uint i [[instance_id]],constant packed_float3 *sphere [[buffer(0)]],
                     constant uchar4 *paint [[buffer(1)]],constant Bone *bones [[buffer(2)]],constant Frame &f [[buffer(3)]],constant int &count [[buffer(4)]]){
        constant Bone &b=bones[i];
        float3 u=sphere[v];
        Skin o;
        float3 p=b.c.xyz+out(b,u*b.r.xyz);
        o.at=screen(f,p);o.u=u;o.n=normalize(out(b,u/b.r.xyz));
        o.tint=half3(paint[i*count+v].rgb)/255.h;
        o.kind=int(b.r.w);o.id=i;
        bool glass=o.kind>=6;
        o.ao=glass ? 1:openness(bones,p,i,f.gaze.w);
        o.key=glass ? 1:occlude(bones,p,f.key.xyz,i,.47);
        return o;
    }
    // Dark cornea with a warm translucent limbus. The reflections follow the
    // window, so the key light stays in place when the face turns.
    static float3 glass(constant Frame &f,float3 n,bool small,float grown){
        float x=n.x,y=dot(n,f.up.xyz),z=saturate(dot(n,f.cam.xyz)),r=length(float2(x,y));
        int light=int(f.cam.w);
        float3 c=hex(0x060408)+float3(.016,.012,.008)*(1-z);
        c+=hex(0x875622)*exp(-sq((r-.861)/.045))*ss(.38,.99,-.68*x-.74*y);
        c+=hex(0x181421)*ss(.09,.92,y);
        float curve=y+.29-.226*x*x,room=ss(-.10,.17,curve);
        float deep=exp(-sq((r-.752)/.132))*(.44-.37*y);
        c+=hex(0x622f14)*deep+hex(0x594342)*(.27*(1-room)*ss(.99,.29,r));
        c+=hex(0x826451)*(.10*exp(-sq(curve/.046))*ss(.93,.56,r));
        float s=x-.44+.31*y*y,v1=y-.34+.23*x*x;
        float pane=ss(.47,.32,abs(s))*ss(.48,.33,abs(v1))*(1-.81*exp(-sq((s+.24)/.039)))*(1-.7*exp(-sq((v1-.12)/.052)));
        if(light==2)c+=hex(0xffb759)*(.29*exp(-sq((x+.36)/.27)-sq((y-.264)/.192)));
        else c+=hex(light==1 ? 0xf2b26d:0xb0cbe3)*(.144*pane);
        c+=hex(0x383334)*(exp(-sq((x+.43)*2.45)-sq((y+.408)*3.45))*ss(1,.71,r));
        c+=hex(0x211712)*(ss(.71,.97,r)*ss(0,.72,-x+.27*y));
        c+=float3(.072,.066,.057)*exp(-sq((x+.667)*13)-sq((y+.385)*7));
        c*=1-.45*grown*ss(.36,.78,y);
        float u=x-(light==1 ? .48:light==2 ? -.37:.335)-f.gaze.x,v=y-(light==2 ? .267:.246)-f.gaze.y;
        float d=sqrt(sq((u-v)*.707/.182)+sq(((v+u)*.707+.232*sq(u-v))/.145));
        d*=(light==2 ? 1.11:1.)*(small ? .81:1.);
        c+=hex(0xffebc8)*(.148*exp(-d*d*.53));
        return mix(c,hex(light==0 ? 0xfff4e3:0xffdda1),ss(1.176,.79,d)*(.98-.23*d*d+.28*v));
    }
    fragment half4 skinlight(Skin in [[stage_in]],constant Bone *bones [[buffer(2)]],constant Frame &f [[buffer(3)]]){
        float3 n=normalize(in.n);
        if(in.kind==7)return half4(half3(glass(f,n,true,0)),1);
        // The belly is bare where it nearly touches the wood, and in its own shadow.
        float belly=1.-.8*f.gaze.w*ss(-.3,-.85,n.y);
        float3 coat=float3(in.tint)*(.50+.30*dot(n,f.key.xyz)*in.key)*(.45+.55*in.ao)*belly*f.tint.xyz*f.tint.w*.86;
        if(in.kind==6){
            float2 u=in.u.xy;
            float w=shut(bones[in.id],u);
            float3 g=glass(f,n,false,f.up.w)*(1-.35*ss(-.35,.0,w)*step(.02,bones[in.id].lag.w));
            float3 lid=float3(in.tint)*(.55+.30*dot(n,f.key.xyz))*f.tint.xyz*f.tint.w;
            float seam=u.y+.073-.29*u.x*u.x;
            lid*=1-.72*ss(.8,1.,bones[in.id].lag.w)*exp(-sq(seam/.05))*ss(.95,.7,abs(u.x));
            return half4(half3(mix(g,lid,ss(-.02,.02,w))),1);
        }
        return half4(half3(film(coat)),1);
    }
    """
}
