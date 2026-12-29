import Foundation
import simd

typealias P=SIMD2<Float>

// Something that moves towards a place and may overshoot a little.
struct Spring {
    var x:Float,v:Float=0
    init(_ x:Float){self.x=x}
    mutating func go(_ to:Float,_ speed:Float,_ damping:Float=1,_ dt:Float){
        var left=dt
        while left>0 {
            let h=min(left,1/240);left-=h
            v+=((to-x)*speed*speed-2*damping*speed*v)*h
            x+=v*h
        }
    }
}

// One line of silk with an icon on the end of it. A chain of points with
// almost no weight, and one point with all of it. Lengths are in points and
// y points down.
final class Cord {
    static let gravity:Float=1900
    static let count=13
    static let top:Float=28               // under the beam
    static let floor:Float=410            // behind the board
    let id:Int
    // Kept as distances from its own place on the beam. Far from zero the
    // rounding alone would keep a thread trembling.
    private var q:[P],old:[P],base:P
    var pts:[P] {q.map{$0+base}}
    var x:Spring,length:Spring,size:Spring
    var place:Float,reach:Float,wide:Float
    var angle:Float=0,spin:Float=0        // of the icon, in the picture
    var twist:Float=0,whirl:Float=0       // and around its thread
    // How readily everything moves: 0 barely, 1 gently, 2 lively.
    static var give:Float=1
    var steady=false                      // pointed at, so it holds still to be read
    var pop=Spring(0)                     // a small swell when it is chosen
    private(set) var pluck:Float = -1     // since it was chosen; a gleam runs up the silk
    var dust:Float=0                      // 0 used, 1 not touched for months
    var delay:Float=0
    let phase:Float
    // Asked to quit, silk winds around the icon, as a spider wraps what it
    // catches. It takes as long as an app is given to leave. Once the app has
    // gone the rest goes on quickly, and if it stays the silk comes off.
    // Still open after that, it hangs loosely wound for as long as it stays.
    enum Winding {case none,on,loose,done,off}
    private(set) var winding=Winding.none
    private(set) var wound:Float=0        // 0 none, 1 all of it
    private(set) var slack:Float=0        // coming off, 0 to 1
    private var waited:Float=0
    static let patience:Float=5,loosely:Float=0.55
    // After the cut: how many points stay up on the beam, and how long ago.
    private(set) var cut:Int?
    private(set) var since:Float=0
    private(set) var loose:Float=0        // since nobody holds the rest
    private var fall=P(0,0),drop=P(0,0)
    var held=false
    private var calm:Float=0
    private var lively:Float=1            // brisk, as it was over the last second
    var brisk:Float=0                     // how much it is moving

    init(id:Int,x:Float,length:Float,size:Float,dropping:Bool){
        self.id=id;place=x;reach=length;wide=size
        self.x=Spring(x);self.length=Spring(dropping ? 6:length);self.size=Spring(size)
        phase=Float((id*61)%97)/9.7
        let l=dropping ? 6:length
        base=P(x,Self.top)
        q=(0..<Self.count).map{P(0,l*Float($0)/Float(Self.count-1))}
        old=q
        if dropping {twist=0.6*sin(phase*3);whirl=1.2*cos(phase*5)}
    }
    var end:P {cut==nil ? q[Self.count-1]+base:fall}
    // The middle of the icon.
    var center:P {let d=wideNow/2+8;return end+P(-sin(angle),cos(angle))*d}
    var wideNow:Float {max(1,size.x)}
    var gone:Bool {cut != nil && since>1.2 && loose>1.2}
    var fallen:Bool {cut != nil && center.y-wideNow>Self.floor+30}

    func push(_ v:P){
        guard cut==nil else{return}
        stir()
        old[Self.count-1]-=v/240
        whirl+=v.x*0.011
    }
    // Chosen: a short tug, as if to ask "this one?"
    func tug(){
        guard cut==nil else{return}
        stir();pluck=0;pop.v+=2.7
        length.v+=130*(0.5+0.5*min(1,Self.give))
        whirl+=(phase>5 ? 5.5:-5.5)*min(1,Self.give)
    }
    func wind(_ w:Winding,atOnce:Bool=false){
        guard w != winding else{return}
        switch w {
        case .on:if winding != .none && winding != .loose {wound=0};waited=0;slack=0;if atOnce {wound=1}
        case .loose:slack=0;if atOnce {wound=Self.loosely}
        case .done:if winding == .none {return};if atOnce {wound=1}
        case .off:if winding != .on && winding != .loose {return};if atOnce {wound=0;winding = .none;return}
        case .none:wound=0;slack=0
        }
        winding=w
    }
    // Says whether there is something new to draw.
    func turn(_ dt:Float)->Bool{
        switch winding {
        case .none:return false
        case .on:
            guard wound<1 else{return false}
            waited+=dt;wound=max(wound,1-pow(1-min(1,waited/Self.patience),1.5))
            // It turns a little under the silk, one way and the other.
            stir();whirl+=4.2*cos(waited*4.8+phase)*min(1,Self.give)*min(1,(Self.patience-waited)*2)*dt
        case .loose:
            guard abs(wound-Self.loosely)>0.004 else{return false}
            wound+=(Self.loosely-wound)*min(1,dt*3.2)
        case .done:
            guard wound<1 else{return false}
            wound=min(1,wound+dt/0.45)
        case .off:
            slack+=dt/0.7
            if slack>=1 {winding = .none;wound=0;slack=0}
        }
        return true
    }
    func shiver(_ strength:Float){
        let amount=strength*min(1.5,Self.give)
        for i in 2..<Self.count-1 {old[i].x-=amount*sin(Float(i)*2.4+phase)/240}
        push(P(amount*0.30,0))
    }
    // The spider bites through at a point. What is below goes down with the
    // icon. What is above has lost its weight and springs back.
    func snap(at i:Int){
        guard cut==nil else{return}
        let k=max(1,min(Self.count-2,i))
        let end0=end
        stir();cut=k;since=0
        fall=end0;drop=(q[Self.count-1]-old[Self.count-1])*240
        spin+=drop.x*0.004+(phase>5 ? 0.9:-0.9)
        // With the spider on it the rest only jerks.
        for j in 0..<Self.count {old[j]=q[j]}
        for j in 1...k where !held {old[j]=q[j]+P(sin(Float(j)*1.7+phase)*0.5,1.9*Float(j)/Float(k))}
    }
    // Within a hair of the same place for a while: nothing to work out until
    // something changes. Speed can't tell, rounding alone keeps it above zero.
    private var quiet:Float=0,rest=P(0,0),faced:Float=0
    private(set) var resting=false
    func stir(){quiet=0;resting=false}
    func step(_ dt:Float){
        if delay>0 {delay-=dt;return}
        if pluck>=0 {pluck+=dt;if pluck>0.5 {pluck = -1}}
        if pluck>=0 || abs(pop.x)>0.002 || abs(pop.v)>0.02 {stir()}else{pop=Spring(0)}
        if held || abs(place-x.x)>0.05 || abs(reach-length.x)>0.05 || abs(wide-size.x)>0.05 || cut != nil {stir()}
        if resting {return}
        if base.x != place {
            let d=P(base.x-place,0);base.x=place
            for i in 0..<Self.count {q[i]+=d;old[i]+=d}
        }
        let before=x.x
        x.go(place,7.5,0.95,dt);size.go(wide,9,0.9,dt);pop.go(0,17,0.42,dt)
        // Moving house: most of the thread comes along, so it swings a
        // little and is soon quiet again.
        if cut==nil {
            let move=(x.x-before)*0.93
            for i in 1..<Self.count {q[i].x+=move;old[i].x+=move}
            calm=max(0,min(1,abs(x.v)/90)+calm*0.2)>0.3 ? 1:max(0,calm-dt*0.8)
        }
        if cut==nil {length.go(reach,8.5,0.84,dt)}
        let seg=max(0.5,length.x)/Float(Self.count-1),last=Self.count-1,was=center
        var left=dt
        while left>0 {
            let h=min(left,1/240);left-=h
            let air:Float=pow(steady ? 0.004:mix(0.20,0.02,max(calm,0.75*max(0,1-lively*2.5))),h),light:Float=pow(cut==nil || held ? 0.12:0.02,h)
            let free=cut==nil ? last:cut!,whole=cut==nil,top=P(x.x-place,0)
            // A cut end is so light that the air almost holds it.
            let weight=P(0,Self.gravity*h*h*(whole || held ? 1:0.05))
            let goal=whole ? seg:held ? seg*(1-0.05*exp(-since*5)*sin(since*17)-0.03*min(1,since*3)):seg*max(0.5,1-loose*1.9)
            q.withUnsafeMutableBufferPointer{p in old.withUnsafeMutableBufferPointer{o in
                for i in 1...free {
                    let v=(p[i]-o[i])*(i==last ? air:light)
                    o[i]=p[i];p[i]+=v+weight
                }
                p[0]=top
                for _ in 0..<8 {
                    for i in 0..<free {
                        let d=p[i+1]-p[i],l=simd_length(d)
                        guard l>goal,l>1e-4 else{continue}
                        let a:Float=i==0 ? 0:1,b:Float=i+1==last ? 0.03:1
                        let move=d*((l-goal)/l/(a+b))
                        p[i]+=move*a;p[i+1]-=move*b
                    }
                }
                // Nothing may be further from the beam than its own piece.
                if whole || held {
                    for i in 1...free {
                        let d=p[i]-p[0],l=simd_length(d),most=seg*Float(i)
                        if l>most {p[i]=p[0]+d*(most/l)}
                    }
                }
            }}
            if cut==nil {
                let u=q[last]-q[last-2],want=atan2(-u.x,max(0.001,u.y))
                spin+=((want-angle)*190-spin*17)*h
                angle+=spin*h
            }else{
                drop.y+=Self.gravity*0.9*h
                fall+=drop*h;angle+=spin*h
            }
            whirl+=(-twist*20-whirl*(steady ? 7:3))*h
            twist+=whirl*h
            if abs(twist)>0.9 {twist=0.9*(twist<0 ? -1:1);whirl *= -0.3}
        }
        if cut != nil {since+=dt;loose=held ? 0:loose+dt}
        // What can be seen moving, in points a second.
        let seen=simd_length(center-was)/max(dt,0.001)
        brisk=max(seen*0.02,abs(whirl)*0.5,abs(length.v)*0.02,abs(x.v)*0.03,cut==nil ? 0:1)
        // The last faint swing dies quickly, or it would take half a minute.
        lively=max(brisk,lively*exp(-dt*1.4))
        if cut != nil || simd_length(center-rest)>0.15 || abs(twist-faced)>0.012 {quiet=0;rest=center;faced=twist}else{quiet+=dt}
        if quiet>0.7 {resting=true;brisk=0}
    }
    // A point on the thread, counted down from the beam in points.
    func at(_ depth:Float)->P{
        let f=max(0,min(Float(Self.count-1),depth/max(0.5,length.x)*Float(Self.count-1))),i=min(Self.count-2,Int(f))
        return base+q[i]+(q[i+1]-q[i])*(f-Float(i))
    }
    func index(_ depth:Float)->Int {max(2,min(Self.count-2,Int((depth/max(0.5,length.x)*Float(Self.count-1)).rounded())))}
}

// Where everything hangs. Longest first, from the left.
enum Rack {
    static let left:Float=22,width:Float=716
    struct Spot {var x:Float,length:Float,size:Float}
    static func share(_ v:Double,_ top:Double)->Float {Float(max(0,min(1,v/max(top,1e-9))))}
    static func spots(_ shares:[Float])->[Spot]{
        guard !shares.isEmpty else{return []}
        var z=shares.map{23+27*pow($0,0.85)}
        let gap:Float=shares.count>30 ? 3:5
        let k=min(1,(width-gap*Float(z.count-1))/z.reduce(0,+));z=z.map{$0*k}
        let g=min(24,(width-z.reduce(0,+))/Float(max(1,z.count-1)))
        var x=left
        return zip(shares,z).map{s,a in
            defer{x+=a+g}
            return Spot(x:x+a/2,length:16+210*s,size:a)
        }
    }
    // The height of a pencil mark. An icon hangs with its top edge on it.
    static func mark(_ share:Float)->Float {Cord.top+16+8+210*share}
}
