import simd

typealias V=SIMD3<Float>
@inline(__always) func sat(_ x:Float)->Float{min(1,max(0,x))}
@inline(__always) func sq(_ x:Float)->Float{x*x}
@inline(__always) func smooth(_ a:Float,_ b:Float,_ x:Float)->Float{let t=sat((x-a)/(b-a));return t*t*(3-2*t)}
@inline(__always) func mix(_ a:Float,_ b:Float,_ t:Float)->Float{a+(b-a)*t}
@inline(__always) func mix(_ a:V,_ b:V,_ t:Float)->V{a+(b-a)*t}
@inline(__always) func hex(_ c:Int)->V{V(Float(c>>16),Float((c>>8)&255),Float(c&255))/255}

// A body frame. Columns are right, up and forward, in the world.
struct Basis {
    var x=V(1,0,0),y=V(0,1,0),z=V(0,0,1)
    @inline(__always) static func *(a:Basis,p:V)->V{a.x*p.x+a.y*p.y+a.z*p.z}
    static func *(a:Basis,b:Basis)->Basis{Basis(x:a*b.x,y:a*b.y,z:a*b.z)}
    @inline(__always) func inv(_ p:V)->V{V(dot(p,x),dot(p,y),dot(p,z))}
    static func yaw(_ a:Float)->Basis{let s=sin(a),c=cos(a);return Basis(x:V(c,0,-s),y:V(0,1,0),z:V(s,0,c))}
    static func pitch(_ a:Float)->Basis{let s=sin(a),c=cos(a);return Basis(x:V(1,0,0),y:V(0,c,s),z:V(0,-s,c))}
    static func roll(_ a:Float)->Basis{let s=sin(a),c=cos(a);return Basis(x:V(c,s,0),y:V(-s,c,0),z:V(0,0,1))}
    static func along(_ d:V)->Basis{
        let y=normalize(d),x=normalize(cross(y,abs(y.z)<0.98 ? V(0,0,1):V(0,1,0)))
        return Basis(x:x,y:y,z:cross(x,y))
    }
}

enum Part:Int {case head,socket,rump,palp,leg,toe,eye,side}

struct Solid {
    var part:Part
    var center:V,r:V
    var axes:Basis
    var coat:Float
    var id:Int
    @inline(__always) func uv(_ p:V)->V{axes.inv(p-center)/r}
    @inline(__always) func normal(_ u:V)->V{normalize(axes*(u/r))}
}

// Everything about the body that changes slowly, as it grows. The five ages
// are the drawn ones. Any day in between is a blend of its two neighbours.
struct Growth {
    let stage:Float
    let baby:Float,young:Float,old:Float,age:Float
    init(_ g:Float){
        let s=max(0,min(4,g));stage=s
        baby=sat(1-s);young=sat(1-abs(s-1));old=sat(s-3)
        age=s<2 ? 0:s<3 ? 0.57*(s-2):0.57+0.43*(s-3)
    }
    // Quick at first and then slower and slower. Half a year is old.
    init(days:Double){
        let table:[(Double,Float)]=[(0,0),(3,0.1),(14,0.75),(30,1.25),(60,2),(120,3),(200,4)]
        var g=table.last!.1
        for (a,b) in zip(table,table.dropFirst()) where days<b.0 {
            g=mix(a.1,b.1,Float(max(0,days-a.0)/(b.0-a.0)));break
        }
        self.init(g)
    }
    func pick(_ b:Float,_ y:Float,_ m:Float,_ o:Float)->Float{
        let s=stage
        return s<1 ? mix(b,y,s):s<2 ? mix(y,m,s-1):s<3 ? m:mix(m,o,s-3)
    }
    func pick(_ b:V,_ y:V,_ m:V,_ o:V)->V{
        V(pick(b.x,y.x,m.x,o.x),pick(b.y,y.y,m.y,o.y),pick(b.z,y.z,m.z,o.z))
    }
}

struct Pose {
    var body=Basis()                      // the whole animal, off the ground
    var turn:Float=0,swivel:Float=0,tilt:Float=0,lift:Float=0
    var height:Float=0,lean:Float=0,flat:Float=0,side:Float=0
    var tail:Float=0                      // the rump, up or down
    var palps:(Float,Float)=(0,0)
    var feet=[[V]](repeating:[V](repeating:.zero,count:4),count:2)
    var lid:Float=0                       // 1 is shut
    var gaze=SIMD2<Float>.zero
    static func rest(_ g:Growth)->Pose{
        var p=Pose()
        p.height=g.pick(0.075,0.08,0.06,-0.011)
        p.flat=0.045*g.age;p.lean=0.092*g.age
        p.lift=g.pick(0.153,0.092,0.062,0.096)
        return p
    }
}

// Two solids for the body, seventeen for each side.
enum Anatomy {
    static let count=36
    static let legs=[7,10,13,16]          // offset of each hip segment within a side
    static func solids(_ p:Pose,_ g:Growth)->[Solid]{
        var out=[Solid]();out.reserveCapacity(count)
        func add(_ part:Part,_ c:V,_ r:V,_ a:Basis,_ fur:Float){
            out.append(Solid(part:part,center:p.body*c,r:r,axes:p.body*a,coat:fur,id:out.count))
        }
        let root=Basis.yaw(p.turn)
        let head=root*Basis.yaw(p.swivel)*Basis.roll(p.tilt)*Basis.pitch(-p.lift)
        var neck=root*V(0,g.pick(1.048,1.007,0.838,0.79),p.lean)
        neck.x+=p.side;neck.y+=p.height
        var size=g.pick(V(1.153,1.017,0.974),V(1.20,0.908,0.935),V(1.291,0.791,0.929),V(1.337,0.776,0.938))
        size.y*=1-p.flat
        add(.head,neck,size,head,g.pick(0.161,0.112,0.084,0.132))
        let back=root*Basis.pitch(p.tail)
        let rump=back*V(0,g.pick(0.55,0.794,0.794,0.794)-0.6,g.pick(-0.78,-0.946,-0.946,-0.946))+V(0,0.6+p.height*0.55,0)
        add(.rump,rump,g.pick(V(0.561,0.49,0.569),V(1.046,0.726,1.059),V(1.046,0.726,1.059),V(1.046,0.726,1.059)),back,0.108)
        for i in 0..<2 {
            let s:Float=i==1 ? 1:-1
            func face(_ v:V)->V{neck+head*V(v.x*s,v.y,v.z)}
            let e=g.pick(0.503,0.447,0.403,0.404)
            let eye=face(V(e+g.pick(0.021,0.033,0.052,0.052),g.pick(-0.04,0.018,0.018,-0.005)+0.057*p.flat,g.pick(0.703,0.718,0.737,0.826)))
            let away=head*V(s*0.265,0.046,0.965)
            add(.socket,eye-away*0.149,V(e+0.087,e+0.087,e+0.012),head*Basis.yaw(s*0.268),g.pick(0.037,0.043,0.043,0.043))
            add(.eye,eye,V(e,e*(1-0.02*g.old),e),head,0.105)
            let temple=face(V(g.pick(1.066,1.035,1.101,1.101),0.09,g.pick(0.364,0.41,0.41,0.41)))
            add(.socket,temple-head*V(s*0.11,0,0.06),V(0.13,0.13,0.12),head,0.05)
            add(.side,temple-head*V(s*0.3,0,0),V(repeating:0.05),head,0)
            let wag=i==0 ? p.palps.0:p.palps.1
            let base=face(V(g.pick(0.315,0.347,0.347,0.347),g.pick(-0.598,-0.537,-0.439,-0.418)+wag*0.5,g.pick(0.946,0.985,0.985,0.985)+abs(wag)*0.18))
            add(.palp,base,g.pick(V(0.133,0.113,0.199),V(0.156,0.128,0.224),V(0.156,0.128,0.224),V(0.156,0.128,0.224)),head*Basis.roll(-s*0.37)*Basis.pitch(0.23+wag*0.9),g.pick(0.138,0.159,0.159,0.185))
            for j in 0..<4 {
                let k=Float(j),z=0.695-0.434*k,first=j==0
                func grown(_ b:V,_ y:V,_ m:V,_ o:V)->V{let v=g.pick(b,y,m,o);return V(v.x*s,v.y,v.z)}
                var hip=grown(V(0.721,0.317,z-0.24),V(0.721,0.385,z-0.24),V(0.721,0.385,z-0.24),V(0.721,0.385,z-0.24))
                let kx:Float=1.13+0.05*k,ky:Float=0.524-0.035*k
                var knee=grown(V(0.891+0.034*k,0.324,z*0.81),V(kx*1.003,ky+0.184,z),V(kx,ky,z),V(kx,ky-0.061,z))
                var paw=Anatomy.paw(i,j,g)
                let step=p.feet[i][j]
                paw+=step;knee+=step*0.46
                // Knees point outwards and up when the leg folds.
                let fold=max(0,-p.height-0.05)
                hip.y+=p.height*0.62;knee.y+=p.height*0.46+fold*0.35;knee.x+=s*fold*0.22
                func limb(_ part:Part,_ a:V,_ b:V,_ w:Float,_ pad:Float,_ fur:Float){
                    add(part,root*((a+b)*0.5),V(w,length(b-a)*0.5+pad,w*0.97),root*Basis.along(b-a),fur)
                }
                limb(.leg,hip,knee,g.pick(0.14,0.17,0.226,0.226),0.101,0.104)
                limb(.leg,knee,mix(knee,paw,0.695),g.pick(0.153,0.146,first ? 0.209:0.184,first ? 0.209:0.184),0.127,g.pick(0.091,0.086,first ? 0.134:0.124,0.161))
                limb(.toe,mix(knee,paw,0.611),paw,g.pick(0.144,0.128,0.163,0.163),g.pick(0.111,0.126,0.126,0.126),g.pick(0.077,0.069,0.069,0.069))
            }
        }
        return out
    }
}
