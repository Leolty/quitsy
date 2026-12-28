import Foundation
import simd

// Hair grown one strand at a time on the resting body, kept in the frame of
// the bone it stands on. Bones move, and the hair goes with them.
struct Strand {
    var root:SIMD4<Int16>                 // place on the ellipsoid, radius
    var p1:SIMD4<Int16>,p2:SIMD4<Int16>,p3:SIMD4<Int16>,p4:SIMD4<Int16>
    var tint:SIMD4<Int16>                 // colour, bone
}

struct Fur {
    var under:[Strand]=[]                 // short and dense, two segments each
    var over:[Strand]=[]                  // long, four segments each
    var skin:[SIMD4<UInt8>]=[]            // colour at every vertex of every bone
    static let rings=20,sectors=32
    static let unit:Float=16000

    // Unit sphere, shared by all bones.
    static let sphere:[V]=(0...rings).flatMap{j in (0...sectors).map{i in
        let a=Float.pi*Float(j)/Float(rings),b=2*Float.pi*Float(i)/Float(sectors)
        return V(sin(a)*sin(b),cos(a),sin(a)*cos(b))
    }}
    static let triangles:[UInt16]=(0..<rings).flatMap{j in (0..<sectors).flatMap{i->[UInt16] in
        let a=UInt16(j*(sectors+1)+i),b=a+UInt16(sectors+1)
        return [a,b,a+1,a+1,b,b+1]
    }}

    private struct Dice {
        var s:UInt32
        mutating func next()->Float{s=s&*1664525&+1013904223;return Float(s>>8)/16777216}
        mutating func jitter()->Float{2*next()-1}
        mutating func vector()->V{V(jitter(),jitter(),jitter())}
    }

    init(_ g:Growth,coat:Int,detail:Float=1){
        let rig=Anatomy.solids(Pose.rest(g),g)
        skin=rig.flatMap{a in Self.sphere.map{u in
            let c=a.part == .eye ? Markings.lid(u,coat:coat,g):Markings.color(a,u,coat:coat,g)
            return SIMD4(UInt8(255*sat(c.x)),UInt8(255*sat(c.y)),UInt8(255*sat(c.z)),255)
        }}
        let hairy=rig.filter{$0.coat>0}
        var parts=[[Strand]](repeating:[],count:hairy.count*3)
        let lock=NSLock()
        DispatchQueue.concurrentPerform(iterations:parts.count){i in
            let made=Self.grow(hairy[i/3],layer:i%3,rig:rig,g,coat:coat,detail:detail)
            lock.lock();parts[i]=made;lock.unlock()
        }
        for (i,p) in parts.enumerated(){if i%3==0{under+=p}else{over+=p}}
    }

    private static func pack(_ v:V,_ w:Float)->SIMD4<Int16>{
        func f(_ x:Float)->Int16{Int16(max(-32000,min(32000,x*unit)))}
        return SIMD4(f(v.x),f(v.y),f(v.z),f(w))
    }

    private static func grow(_ a:Solid,layer:Int,rig:[Solid],_ g:Growth,coat:Int,detail:Float)->[Strand]{
        var dice=Dice(s:UInt32(1847+431*a.id+layer*127))
        let r=a.r,area=4*Float.pi*(r.x*r.y+r.y*r.z+r.x*r.z)/3
        let head=a.part == .head,palp=a.part == .palp,leg=a.part == .leg||a.part == .toe,eye=a.part == .eye
        let baby=g.baby,age=g.age
        let density:Float=layer==0 ? 2700:layer==1 ? 900:head ? 172:palp ? 251:120
        let count=max(1,Int(area*density*detail))
        // Fewer hairs than the studio portrait, so each is a little thicker.
        let thick:Float=layer==0 ? 0.0049:layer==1 ? 0.0031:0.0022
        var out=[Strand]();out.reserveCapacity(count)
        for i in 0..<count {
            let h=2*((Float(i)+0.5)/Float(count))-1,t=Float(i)*2.3999632+dice.next()*0.003,w=sqrt(max(0,1-h*h))
            let u=normalize(V(cos(t)*w,h,sin(t)*w)+dice.vector()*(0.32/sqrt(Float(count))))
            let n=a.normal(u),root=a.center+a.axes*(r*u)
            var comb=V(0.24*u.x,-0.54,-0.95)
            if head {
                comb=V(u.x*1.16,-0.47+0.71*u.y,-1)
                comb.x+=1.65*baby*smooth(0.79,0.98,u.y)
                if layer>0 {comb.x+=0.38*sin(35*u.x+9*u.y)}
            }
            let grouping=0.5+0.5*cos(u.x*59+2.3*sin(u.z*43)+u.y*25)
            if palp {comb=V(0.39*u.x,-0.48+0.63*u.y,1.21)}
            let brow=age>0 && a.part == .socket && r.x>0.3 && u.y>0
            if brow {comb=V(a.center.x>0 ? 0.78:-0.78,-0.44,0.87)}
            if eye {comb=V(u.x*0.7,-0.52+0.84*u.y,0.26)}
            if leg {comb=V(0.13*u.x,1,0.13*u.z)}
            var flow=a.axes*comb
            flow=normalize(flow-n*dot(flow,n))
            var q=(palp ? 1.17:1)*a.coat*(layer==0 ? 0.85:layer==1 ? 1.34:2.53)
            if brow {q*=1+1.49*age*smooth(0,0.62,u.y)}
            var len=q*(0.95+0.36*dice.jitter()+(layer==2 ? 0.33:0.12)*dice.jitter())
            if head && u.z>0 {
                len*=1-0.48*smooth(0.86,0.26,u.y)
                len*=1-0.64*baby*smooth(0.27,0.02,abs(u.x))*smooth(0.7,0.33,abs(u.y))
            }
            if head && layer==2 {
                len*=smooth(0.087,0.79,u.y)*(0.57+0.69*grouping)*mix(1,0.731,baby)
                if u.z>0.31 {len*=0.88}
            }
            if !head && layer==2 {len*=palp ? 0.708:0.66}
            if palp && layer==1 {len*=1.125}
            if head && age>0 {
                let crest=exp(-sq((u.x+0.121)/0.21)-sq((u.z-0.38)/0.26))
                len*=1+age*crest*(0.8+0.91*grouping)
            }
            if head && baby>0 {
                let tuft=exp(-sq((u.x+0.226)/0.185)-sq((u.z-0.18)/0.38))
                len*=1+baby*(layer==2 ? 0.13:0.64)*tuft
                if layer==2 {len=min(len,mix(1,0.439,baby))}else{len*=mix(1,0.86+0.34*grouping,baby)}
            }
            if palp {len*=0.94+0.28*grouping}
            var radius=thick*(1+0.34*dice.jitter())
            let bright=0.957+0.236*dice.jitter()+0.164*dice.jitter()
            let silver=dice.next()
            let bent=dice.vector()*(layer==2 ? 0.147:0.197)
            let wave=V(sin(53*u.z+23*u.y),cos(61*u.x+11*u.z),sin(32*u.y-59*u.x))*0.23
            var base=normalize(n+flow*(layer==2 ? 0.08:palp ? 0.735:0.476)+bent+wave)
            if head && layer==1 && baby>0 {base=normalize(base+wave*1.52*baby)}
            var tipDir=normalize(n*0.41+flow*(layer==2 ? 0.26:1.17)+bent*1.46+wave)
            if palp {
                base=normalize(base+a.axes.z*0.44)
                tipDir=normalize(a.axes*V(0.52*u.x,1.05*u.y-0.591,0.76)+bent*1.28+wave)
            }
            // Long brows, whiskers and a swept crown come with the years.
            let dir:Float=a.center.x>0 ? 1:-1,inner=u.x*dir
            let arch=brow ? smooth(0.35,0.77,u.y)*smooth(0.14,0.62,u.z)*smooth(0.83,0.41,abs(inner)):0
            let whisk=palp ? smooth(-0.38,0.5,u.z)*smooth(0.94,0.26,abs(u.y)):0
            let clump=0.5+0.5*sin(u.x*27+u.y*6+sin(21*u.z)*2.7)
            if head && age>0 {
                let sweep=V(tanh(u.x*14)*0.86,-0.92,0.22)
                base=mix(base,normalize(base+sweep*0.66),age)
                tipDir=mix(tipDir,normalize(sweep+wave+bent),age*0.93)
                len*=1+age*(0.49+0.67*clump)*smooth(0.26,0.78,u.y+0.51*abs(u.x))
            }
            if arch>0 {
                let f=arch*pow(age,0.96),out=V(dir*(0.85+inner*0.27),0.33-inner*0.19+0.32*clump,1.17)
                base=mix(base,normalize(out+bent*0.72),sqrt(f))
                tipDir=mix(tipDir,normalize(V(dir*0.95,-0.41-0.45*inner,0.57)+bent+wave*0.51),sqrt(f))
                len+=f*(0.205+0.175*clump+0.124*silver+0.184*dice.jitter())
                radius*=1+0.31*f
            }
            if whisk>0 && age>0 {
                let f=whisk*age*(layer==0 ? 0.22:1),out=V(dir*1.15,-0.36+u.y,0.63)
                base=mix(base,normalize(out+wave*0.42+bent*0.7),sqrt(f))
                tipDir=mix(tipDir,normalize(V(dir*0.98,-0.184+inner*0.52+0.31*clump,0.21)+wave*0.51+bent*0.76),sqrt(f))
                len+=f*(0.331+0.11*clump+0.168*silver)
            }
            if leg {len*=1+0.28*age}
            let flick=dice.vector()*(layer==2 ? 0.015:0.036)
            if len<0.004 {continue}
            // Nobody will ever see hair that grows inside the head or the
            // body. Legs move about, so what they cover is kept.
            let mid=root+(base+tipDir)*(0.35*len)
            if !eye && rig.contains(where:{o in
                guard o.id != a.id,o.part == .head || o.part == .rump || (o.part == .socket && head) else{return false}
                let deep:Float=leg||palp ? 0.45:0.72
                return length_squared(o.uv(mid))<deep && length_squared(o.uv(root))<deep
            }) {continue}
            var tint=eye ? Markings.lid(u,coat:coat,g):Markings.color(a,u,coat:coat,g)
            if age>0 && !eye {
                var grey:Float=head ? 0.15+0.37*smooth(0.65,0.01,u.y):palp ? 0.77:leg ? 0.18+0.71*smooth(0.62,0.13,root.y):0.22
                if brow {grey+=0.66*sqrt(arch)}
                tint=mix(tint,hex(0xfff9ed),sat(age*grey*(0.68+silver*0.82)))
                if palp {tint=mix(tint,hex(0xfaf6f1),0.5*age)}
            }
            if layer==1 {tint=mix(tint,hex(0xffeddd),0.22*silver)}
            if layer==2 {tint=mix(tint,hex(0xffefdb),0.53+0.41*silver)}
            if layer==2 && head {tint=mix(tint,hex(0xffecd4),0.26*baby)}
            if brow {
                let grey:Float=arch*age,shade:Float=1-0.25*grey*(0.35+0.65*clump)
                tint=mix(tint,hex(0xfff5e8),grey*0.20)*shade
            }
            tint*=bright
            let eyeball=brow ? rig[a.id+1].center:.zero
            func at(_ t:Float)->V{
                var p=(mix(base,tipDir,t*0.5)+flick*sin(t*6))*len*t
                if palp && age>0 {p.y+=age*whisk*len*t*t*(0.59*t-0.244)}
                if brow {
                    p.y+=age*t*arch*(0.189+0.061*sin(3.14*t)-0.139*inner+0.13*pow(silver,9)*t)
                    let x=root.x+p.x,k=(x-eyeball.x)/0.425
                    let curve=eyeball.y+0.432*sqrt(max(0,1-k*k))-0.012+0.078*(silver-0.5)
                    p.y+=age*0.69*max(0,curve-root.y-p.y)*smooth(0,0.64,t)*smooth(1.15,0.70,abs(k))
                }
                return a.axes.inv(p)
            }
            let sheen:Float=(layer==0 ? 0.42:layer==1 ? 0.65:0.97)*(0.58+silver*0.58)
            out.append(Strand(root:pack(u,radius*100),p1:pack(at(0.25),sheen),p2:pack(at(0.5),min(1.9,len)),
                              p3:pack(at(0.75),Float(layer)),p4:pack(at(1),silver),
                              tint:{var c=pack(tint,0);c.w=Int16(a.id);return c}()))
        }
        return out
    }
}
