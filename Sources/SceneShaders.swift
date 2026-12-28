// The room around the spider: wall, pencil marks, silk, icons and shadows.
extension Shaders {
    static let scene="""
    struct Room {float4 view;float4 light;float4 marks;float4 pencil;};  // points, px/pt, time | hour, exposure | mix a, mix b
    struct Seg {float4 a,b,k,t;};                               // xyz width | xyz alpha | from, to, phase, kind | direction at both ends
    struct Hung {float4 at,turn,more;};                         // xyz size | angle, twist, dust, alpha | slice, hot, image, clip
    static float4 paper(constant Room &r,float3 p){return float4(p.x/r.view.x*2-1,1-p.y/r.view.y*2,.5-p.z/4000.,1);}
    static float grain(float x){float i=floor(x),f=fract(x);f=f*f*(3-2*f);return mix(hash(float2(i,1.7)),hash(float2(i+1,1.7)),f);}

    struct Flat {float4 at [[position]];float2 uv;};
    vertex Flat sheet(uint v [[vertex_id]]){
        float2 p=float2(v&1 ? 3:-1,v&2 ? -3:1);
        return {float4(p,.999,1),float2(p.x*.5+.5,.5-p.y*.5)};
    }
    fragment half4 plaster(Flat in [[stage_in]],texture2d<half> wall [[texture(0)]],texture2d<half> now [[texture(1)]],texture2d<half> old [[texture(2)]],
                           constant Room &r [[buffer(0)]]){
        constexpr sampler s(filter::linear);
        half3 c=wall.sample(s,in.uv).rgb;
        half a=now.sample(s,in.uv).r*half(r.marks.x)+old.sample(s,in.uv).r*half(r.marks.y);
        // Graphite catches on the plaster, so a line is never quite even.
        a*=half(.72+.5*hash(floor(in.at.xy*.5)));
        c=mix(c,half3(r.pencil.rgb),min(a,1.h)*half(r.pencil.a));
        c+=half((hash(in.at.xy)-.5)/170);
        return half4(c,1);
    }

    struct Silk {float4 at [[position]];float s,d,half_;float4 k;float alpha;float3 dir;float x;};
    vertex Silk silkline(uint v [[vertex_id]],uint i [[instance_id]],const device Seg *segs [[buffer(0)]],constant Room &r [[buffer(1)]]){
        Seg g=segs[i];
        bool end=v&2;float side=v&1 ? 1:-1;
        float w=g.a.w+1.2;
        float2 d=end ? g.t.zw:g.t.xy;
        float3 p=end ? g.b.xyz:g.a.xyz;
        p.xy+=float2(-d.y,d.x)*side*w;
        Silk o;
        o.at=paper(r,p);o.s=end ? g.k.y:g.k.x;o.d=side*w;o.half_=g.a.w;o.k=g.k;o.alpha=g.b.w;
        o.dir=normalize(g.b.xyz-g.a.xyz+1e-5);o.x=p.x/r.view.x;
        return o;
    }
    // Two or three drawn filaments, thinner than a pixel, that show only
    // where they turn towards the light.
    fragment half4 silklight(Silk in [[stage_in]],constant Room &r [[buffer(1)]]){
        int hour=int(r.light.x);
        if(in.k.w==1){
            float a=exp(-sq(in.d/max(.6,in.half_*.62)))*in.alpha;
            return half4(0,0,0,half(a));
        }
        if(in.k.w==2){
            // A drop of light on its way up the thread.
            float len=in.k.z,t=in.s/len;
            float a=(exp(-sq(in.d/1.15))+.42*exp(-sq(in.d/(in.half_*.5))))*exp(-t*t*(t<0 ? 9.:2.6))*in.alpha;
            float3 c=hour==2 ? float3(1,.93,.80):float3(1,.985,.90);
            a=saturate(a);return half4(half3(c*a),half(a));
        }
        float many=in.half_/3.,px=1./r.view.z,ph=in.k.z;
        float w1=1.1*many*sin(in.s*.031+ph*1.7+1.),w2=1.5*many*sin(in.s*.023+ph*2.3+2.);
        float core=.27+.05*many;
        float f0=1-smoothstep(core-px*.5,core+px*.75,abs(in.d));
        float f1=1-smoothstep(0.,px*1.05,abs(in.d-w1)),f2=1-smoothstep(0.,px*1.05,abs(in.d+w2));
        float3 key=normalize(float3(-.52,-.55,.62));
        float along=dot(in.dir,normalize(key+float3(0,0,1)));
        float shine=pow(saturate(1-along*along),3.);
        // The glints slide along the thread as it swings.
        float slide=in.s*.021+ph*3.+in.dir.x*9.;
        float g0=pow(grain(slide),2.6),g1=pow(grain(slide*1.9+4.),4.);
        float body=f0*(.40+.75*g0*shine)+f1*(.14+.75*g1*shine)+f2*(many>1.05 ? .22+.5*g0*shine:.07+.4*g1*g0);
        float halo=exp(-sq(in.d/max(1.1,in.half_*.52)))*(.035+.16*g0*shine);
        float a=saturate((body+halo)*in.alpha);
        float3 c=hour==0 ? mix(float3(.93,.96,.97),float3(1),g0):hour==1 ? mix(float3(1,.90,.74),float3(1,.98,.92),g0):mix(mix(float3(.74,.79,.98),float3(1,.80,.56),ss(.30,.85,in.x)),float3(1,.97,.93),.45*g0);
        return half4(half3(c*a),half(a));
    }

    struct Card {float4 at [[position]];float2 uv;float4 turn;float4 more;float2 pt;float size;};
    vertex Card icon(uint v [[vertex_id]],uint i [[instance_id]],const device Hung *hung [[buffer(0)]],constant Room &r [[buffer(1)]]){
        Hung h=hung[i];
        float2 q=float2(v&1 ? .5:-.5,v&2 ? .5:-.5);
        float a=h.turn.x,t=h.turn.y,deep=-h.more.x*.62;
        float3 p=float3(q.x*h.at.w*cos(t)+deep*sin(t),q.y*h.at.w,-q.x*h.at.w*sin(t)+deep*cos(t));
        p.xy*=1+p.z/360.;
        float2 s=float2(p.x*cos(a)-p.y*sin(a),p.x*sin(a)+p.y*cos(a));
        Card o;
        float3 w=float3(h.at.xy+s,h.at.z+p.z*.5);
        o.at=paper(r,w);o.uv=q+.5;o.turn=h.turn;o.more=h.more;o.pt=w.xy;o.size=h.at.w;
        return o;
    }
    fragment half4 iconlight(Card in [[stage_in]],texture2d_array<half> art [[texture(0)]],constant Room &r [[buffer(1)]]){
        constexpr sampler s(filter::linear,mip_filter::linear,address::clamp_to_edge);
        half4 c=art.sample(s,in.uv,uint(in.more.z));
        float dust=in.turn.z;
        if(in.more.w>0&&in.pt.y>in.more.w)discard_fragment();
        if(c.a<.02h)discard_fragment();
        half3 rgb=c.rgb/max(c.a,.01h);
        int hour=int(r.light.x);
        if(in.more.x>0){rgb=rgb*.42h+.05h;}
        else{
            // Dust greys the colours first, then lies along the top edge and
            // thins out below, in uneven drifts.
            half g=dot(rgb,half3(.3h,.59h,.11h));
            rgb=mix(rgb,half3(g)*.80h+half3(.150h,.138h,.118h),half(min(1.,dust*1.5)*.74));
            float n=hash(floor(in.uv*in.size*2)),x=in.uv.x*6+in.more.z*1.7;
            float drift=.10*sin(x)+.05*sin(x*2.3+1.);
            float lie=(.55*ss(.62,.04,in.uv.y+drift)+.45*ss(.24,.03,in.uv.y+drift*.6))*min(1.,.35+dust)*step(.001,dust);
            rgb=mix(rgb,half3(.74h,.70h,.625h),half(lie*(.74+.20*n)));
            float t=in.turn.y;
            rgb*=half(1-.30*abs(t)+.16*t);
            float band=(in.uv.x*.8+in.uv.y*.6-.72+t*1.7)/.17;
            rgb+=half(.30*exp(-band*band)*saturate(abs(t)*2.2)*(1-.8*dust));
            rgb*=half(1.04-.10*in.uv.y);
        }
        if(hour==1)rgb*=half3(1.02h,.95h,.87h);
        if(hour==2)rgb*=mix(half3(.76h,.79h,.93h),half3(1.0h,.90h,.80h),half(ss(.25,.85,in.pt.x/r.view.x)));
        // Warm while it is pointed at, faded while it has been asked to quit.
        half warm=half(max(0.,in.more.y)),gone=half(max(0.,-in.more.y));
        rgb=mix(rgb,half3(dot(rgb,half3(.3h,.59h,.11h))),.75h*gone)*(1.h+.10h*warm-.48h*gone);
        half a=c.a*half(in.turn.w);
        return half4(rgb*a,a);
    }

    struct Shade {float4 at [[position]];float2 q;float size,soft,alpha;float2 pt;float clip;};
    vertex Shade iconshade(uint v [[vertex_id]],uint i [[instance_id]],const device Hung *hung [[buffer(0)]],constant Room &r [[buffer(1)]]){
        Hung h=hung[i];
        float soft=2.6+h.at.w*.055,e=.5+soft*2.4/h.at.w;
        float2 q=float2(v&1 ? e:-e,v&2 ? e:-e)*h.at.w;
        float2 l=float2(q.x*cos(h.turn.y),q.y);
        float a=h.turn.x;
        float2 s=float2(l.x*cos(a)-l.y*sin(a),l.x*sin(a)+l.y*cos(a));
        Shade o;
        float2 p=h.at.xy+s+float2(6.5,7.5)+h.at.w*float2(.045,.05);
        o.at=paper(r,float3(p,-20));o.q=q;o.size=h.at.w*.5;o.soft=soft;o.alpha=h.turn.w;o.pt=p;o.clip=410;
        return o;
    }
    fragment half4 iconshadow(Shade in [[stage_in]],constant Room &r [[buffer(1)]]){
        if(in.pt.y>in.clip||in.pt.y<28)discard_fragment();
        float rad=in.size*.44;
        float2 d=abs(in.q)-(in.size*.96-rad);
        float dist=length(max(d,0))+min(max(d.x,d.y),0.)-rad;
        float a=ss(in.soft*1.7,-in.soft*1.7,dist)*in.alpha*(int(r.light.x)==2 ? .46:int(r.light.x)==1 ? .42:.34);
        return half4(0,0,0,half(a));
    }

    // What the spider takes away from the light on the board and the wall.
    struct Under {float4 at [[position]];float2 pt;};
    vertex Under ground(uint v [[vertex_id]],constant Room &r [[buffer(1)]],constant float4 &box [[buffer(2)]]){
        float2 p=float2(v&1 ? box.z:box.x,v&2 ? box.w:box.y);
        return {paper(r,float3(p,-10)),p};
    }
    fragment half4 boardshadow(Under in [[stage_in]],constant Bone *bones [[buffer(2)]],constant Frame &f [[buffer(3)]],constant float4 &rise [[buffer(4)]]){
        float x=(in.pt.x-f.place.x)/f.place.z,z=(in.pt.y-f.place.y)/(f.place.z*.17);
        float far=rise.x,w=1+far*.9;
        float amb=exp(-sq((x+.05)/(1.75*w))-sq((z+.32)/(2.2*w)));
        float shade=exp(-sq((x-.32)/(1.62*w))-sq((z+.30)/(1.7*w)));
        float contact=exp(-sq(x/(1.30*w))-sq(z/(1.30*w)));
        float near=0;
        for(int i=0;i<36;i++){
            int k=int(bones[i].r.w);
            if(k!=5&&k!=4)continue;
            float3 c=bones[i].c.xyz;
            float lift=saturate(1-(c.y-.05)*1.6);
            near+=exp(-sq((x-c.x)/.25)-sq((z-c.z)/.42))*(k==5 ? .8:.07)*lift;
        }
        float keep=1-saturate(far);
        float l=(1-.34*amb*(.4+.6*keep))*(1-.40*shade*(.3+.7*keep))*(1-.80*contact*keep*keep)*(1-.85*saturate(near)*keep);
        l=mix(1.,l,ss(410,414,in.pt.y));
        return half4(0,0,0,half((1-l)*rise.y));
    }
    fragment half4 wallshadow(Under in [[stage_in]],constant Bone *bones [[buffer(2)]],constant Frame &f [[buffer(3)]],constant float4 &rise [[buffer(4)]]){
        if(in.pt.y>410||in.pt.y<28)discard_fragment();
        float d=1e3;
        for(int i=0;i<36;i++){
            float3 c=bones[i].c.xyz;float rad=(bones[i].r.x+bones[i].r.y+bones[i].r.z)/3;
            int k=int(bones[i].r.w);
            if(k==4||k==5)rad*=.9;
            float2 p=f.place.xy+f.place.z*float2(c.x,-dot(c,f.up.xyz))+rise.zw;
            float e=length(in.pt-p)-rad*f.place.z;
            float h=saturate(.5+.5*(d-e)/9.);
            d=mix(d,e,h)-9.*h*(1-h);
        }
        return half4(0,0,0,half(ss(rise.x,-rise.x,d)*rise.y));
    }
    """
}
