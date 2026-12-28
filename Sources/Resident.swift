import Foundation
import simd

// The spider who lives here. There is one. It belongs to the Mac and not to
// any app, and it is as old as the last restart.
//
// Its body is a set of springs and its feet stand where they were put until
// they have to step. A jump is a throw: it has a start, a speed and a weight.
final class Resident {
    enum Act {case still,look,crouch,fly,cling,bite,watch,land,descend,sleep}
    private(set) var act=Act.still
    private(set) var time:Float=0         // in this act
    private(set) var clock:Float=0
    var growth:Growth {didSet{size=growth.pick(64,68,68,69);if grounded {scale=size;center=rest;plant()}}}
    private var size:Float=62             // points for one unit of body, at home
    let home:P
    private var center:V                  // of the body, in the picture; y down, z near
    private var scale:Float
    private var body=simd_quatf(angle:0,axis:V(0,1,0))
    private var turn=Spring(0.2),swivel=Spring(-0.1),tilt=Spring(0.05),lift=Spring(0.08)
    private var height=Spring(0.06),tail=Spring(0),lid=Spring(0),gx=Spring(0),gy=Spring(0)
    private var wag=(Spring(0),Spring(0))
    private var planted=[[V]](repeating:[V](repeating:.zero,count:4),count:2)
    private var stepping=[[Float]](repeating:[Float](repeating:1,count:4),count:2)
    private var from=[[V]](repeating:[V](repeating:.zero,count:4),count:2)
    private var foot=[[V]](repeating:[V](repeating:.zero,count:4),count:2)
    private var pose=Pose()
    var eager=true                        // false: no movement of its own
    var night=false
    var pointer:P?                        // what it is looking at
    private var lastSeen:Float=0
    // The errand.
    private(set) var target:Cord?
    private(set) var next=[Cord]()
    private var grip:Float=40,gripIndex=5
    private var a=V.zero,b=V.zero,flight:Float=0.6,apex:Float=60,outward=true
    private var fromBody=simd_quatf(angle:0,axis:V(0,1,0)),toBody=simd_quatf(angle:0,axis:V(0,1,0)),fromScale:Float=62,toScale:Float=34
    private let flightLean:Float=210
    private var permitted=false,called=false
    var bitten:((Cord)->Void)?
    var landed:((Float)->Void)?
    var gaveUp:((Cord)->Void)?
    // Things it does when nobody asks.
    private var nextBlink:Float=2.4,blink:Float = -1,nextGlance:Float=3,glance=P(0,0),glanceUntil:Float=0
    private var nextWag:Float=1.2,wagUntil:Float=0,nextTilt:Float=5,lean:Float=0,nextShuffle:Float=9,face:Float=0.2
    private var paw:(leg:Int,start:Float)?
    private var seed:UInt64=0x2545F491
    private var fallingThread:Float=0     // while coming down after a restart
    private(set) var safety:[P]=[]        // the line it trails when it jumps
    private(set) var safetyFade:Float=0

    init(home:P,growth:Growth){
        self.home=home;self.growth=growth
        size=growth.pick(64,68,68,69)
        scale=size;center=V(home.x,home.y,60);center.y-=0.75*size
        plant()
    }
    private func dice()->Float {seed^=seed<<13;seed^=seed>>7;seed^=seed<<17;return Float(seed&0xffffff)/Float(0x1000000)}
    private func set(_ x:Act){act=x;time=0}
    var busy:Bool {act != .still && act != .sleep}
    var away:Float {min(1,simd_length(center-rest)/70)}
    private var rest:V {V(home.x,home.y-0.75*size,60)}

    // Somebody plucked a thread. It looks up, bobs and waves its palps.
    private var noticed=P(0,0),noticedUntil:Float=0
    func feel(_ p:P){
        lastSeen=clock;noticed=p;noticedUntil=clock+1.3
        if act == .sleep {set(.still)}
        guard act == .still || act == .land else{return}
        wagUntil=clock+0.6;height.v+=1.25;tail.v+=0.9;tilt.v+=dice()<0.5 ? 0.9:-0.9
    }

    // MARK: Errands
    func fetch(_ c:Cord){
        if target===c {called=false}
        guard target !== c,!next.contains(where:{$0===c}) else{return}
        next.append(c)
        if act == .still || act == .sleep || act == .land {begin()}
    }
    // The app has really quit, so the thread may go.
    // Whether it is on its way to this one, or about to set out.
    func minds(_ c:Cord)->Bool{target===c || (next.first===c && (target==nil || act == .watch))}
    func allow(){permitted=true}
    // The app stays open. If it was still waiting for its turn, nobody sets out.
    func callOff(_ c:Cord){next.removeAll{$0===c};if target===c {called=true}}
    private func begin(){
        guard !next.isEmpty else{return}
        target=next.removeFirst();called=false;permitted=false
        while let t=target,t.cut != nil {target=next.isEmpty ? nil:next.removeFirst();_=t}
        guard target != nil else{return}
        set(.look)
    }
    // After a restart a new one comes down from the beam.
    func arrive(){
        set(.descend);scale=size
        center=V(home.x,-60,60);height=Spring(0);plant()
    }
    func jump(to t:Float){while clock<t {step(1/60)}}

    // MARK: The feet
    private func paws(_ turn:Float)->[[V]]{
        let g=growth
        return (0..<2).map{i in (0..<4).map{j in Basis.yaw(turn)*Anatomy.paw(i,j,g)}}
    }
    private func plant(){planted=paws(turn.x);stepping=stepping.map{$0.map{_ in 1}}}
    private func walk(_ dt:Float){
        let want=paws(turn.x)
        for i in 0..<2 {for j in 0..<4 {
            if stepping[i][j]<1 {
                stepping[i][j]=min(1,stepping[i][j]+dt/0.13)
                let t=stepping[i][j]
                planted[i][j]=from[i][j]+(want[i][j]-from[i][j])*(t*t*(3-2*t))
                planted[i][j].y=want[i][j].y+0.20*sin(Float.pi*t)
            }else if simd_length(want[i][j]-planted[i][j])>0.16,!(0..<8).contains(where:{n in ((n/2)+(n%2))%2 != (i+j)%2 && stepping[n%2][n/2]<0.7}) {
                stepping[i][j]=0;from[i][j]=planted[i][j]
            }
        }}
        let back=Basis.yaw(-turn.x)
        for i in 0..<2 {for j in 0..<4 {foot[i][j]=back*planted[i][j]-Anatomy.paw(i,j,growth)}}
    }

    // MARK: One moment
    func step(_ dt:Float){
        clock+=dt;time+=dt
        var wantTurn=face,wantSwivel:Float = -0.10,wantTilt:Float=lean,wantLift:Float=0.08+0.03*growth.age
        var wantHeight:Float=growth.pick(0.075,0.08,0.06,-0.011),wantTail:Float=0,wantLid:Float=0
        var speed:Float=11,stiff:Float=13
        let breath=eager ? sin(clock*(act == .sleep ? 1.15:1.9))*(act == .sleep ? 0.022:0.011):0
        let head=P(center.x,center.y-0.25*scale)
        func look(_ p:P,_ body:Bool){
            let d=p-head
            let yaw=atan2(d.x,max(150,280-abs(d.x)*0.3))
            let up=atan2(-d.y,max(170,abs(d.x)))
            if body && abs(yaw-face)>0.50 {face=max(-0.50,min(0.62,yaw*0.62))}
            wantTurn=body ? face:wantTurn
            wantSwivel=max(-0.46,min(0.46,(yaw-turn.x)*0.8))
            wantLift=max(-0.22,min(0.42,up*0.55))
        }
        switch act {
        case .still:
            if let p=pointer ?? (clock<noticedUntil ? noticed:nil) {look(p,true);lastSeen=clock}
            else if eager {idle(&wantSwivel,&wantLift,&wantTilt)}
            // Left alone long enough it dozes off, sooner at night.
            if eager && pointer==nil && clock-lastSeen>(night ? 38:150) {set(.sleep)}
            if !next.isEmpty {begin()}
        case .sleep:
            wantLid=1;wantHeight = -0.13;wantLift = -0.06;wantTilt=0.13;wantSwivel=0.12
            speed=2.2;stiff=2.4
            if pointer != nil || !next.isEmpty {lastSeen=clock;set(.still)}
        case .look:
            guard let t=target else{set(.still);break}
            speed=13
            let p=t.center;face=max(-1.15,min(0.9,atan2(p.x-head.x,260)*1.05))
            wantTurn=face;look(p,false);wantTurn=face
            if time>0.22 {set(.crouch)}
        case .crouch:
            guard let t=target else{set(.still);break}
            look(t.center,false);wantTurn=face
            // Down on its haunches, and the little wiggle before a jump.
            let u=sat(time/0.18)
            wantHeight = -0.23*u;wantTail = -0.10+0.16*sin(time*30)*sat(time/0.1)*sat((0.32-time)/0.1)
            wantLift+=0.12;stiff=20
            if t.cut != nil {target=nil;set(.still);break}
            if time>0.36 {leap(at:t)}
        case .fly:
            let t=min(1,time/flight)
            center=a+(b-a)*t;center.y-=apex*4*t*(1-t)
            if let c=target,outward {
                let g=hold(c)
                b=b+(g-b)*min(1,dt*14)
            }
            scale=fromScale+(toScale-fromScale)*t
            // Nose first, and only at the end round to the way it will sit.
            let vy = -((b.y-a.y)-apex*4*(1-2*t)),aim=frame(normalize(V((b.x-a.x)*0.9,vy,flightLean)),V(0,1,0))
            let early=simd_slerp(fromBody,aim,ease3(t/0.30))
            body=simd_slerp(early,toBody,ease3((t-0.45)/0.50))
            let reach=sat(t/0.18)*sat((1-t)/0.10)
            stretch(reach,late:sat((t-0.55)/0.35),dt)
            if outward,let c=target {eyes(to:c.center)}
            wantSwivel=0;wantLift=outward ? 0.12:-0.05;stiff=18;wantHeight=0.08
            if t>=1 {outward ? grab():touchdown()}
        case .cling,.bite,.watch:
            guard let c=target else{home_();break}
            follow(c,dt)
            stiff=12;speed=12
            wantHeight=0.02
            let r=side(c)
            if act == .cling {
                // Look round at the room before the bite.
                nibble.go(0,9,0.7,dt)
                wantSwivel=time<0.45 ? 0.30*r:-0.12*r;wantLift=0.06;wantTilt=0.08*r
                if c.cut != nil {c.held=false;set(.watch)}
                else if called {called=false;gaveUp?(c);home_()}
                else if time>0.32 && permitted {set(.bite)}
            }else if act == .bite {
                // Lean over, get the silk between the palps, and through.
                nibble.go(1,13,0.7,dt)
                wantSwivel = -0.62*r;wantLift = -0.05+0.10*sin(time*36);wantTilt=0.16*r
                wag.0.v+=sin(time*46)*26*dt;wag.1.v+=cos(time*41)*26*dt
                if time>0.44 {
                    permitted=false
                    c.snap(at:gripIndex+1);height.v = -1.5;bitten?(c);set(.watch)
                }
            }else{
                // Watch it go.
                nibble.go(-0.1,10,0.6,dt)
                wantLift = -0.34;wantTilt = -0.10*r;wantSwivel = -0.22*r;wantLid=0
                if time>0.70 {home_()}
            }
        case .land:
            wantHeight=growth.pick(0.075,0.08,0.06,-0.011)
            wantTurn=face;stiff=15
            if time>0.12,!next.isEmpty {begin()}
            else if time>0.55 {set(.still);wagUntil=clock+0.8;nextGlance=clock+1.5}
        case .descend:
            let l=home.y-0.75*size
            let y = -50+(l-(-50))*ease3(sat((time-0.25)/2.1))
            center=V(home.x+5*sin(time*2.6)*sat((2.3-time)/1.2),y,60)
            body=simd_quatf(angle:0.10*sin(time*2.2)*sat((2.3-time)/0.8),axis:V(0,0,1))*simd_quatf(angle:0.5*sin(time*1.1)*sat((2.2-time)/1),axis:V(0,1,0))
            dangle(sat((2.28-time)/0.3),dt)
            wantLift=time<1.4 ? 0.22:-0.12;wantSwivel=0.2*sin(time*1.7)
            fallingThread=time<2.4 ? 1:max(0,1-(time-2.4)*1.6)
            if time>2.36 {touchdown()}
        }
        if act != .descend && fallingThread>0 {fallingThread=max(0,fallingThread-dt*1.4)}

        turn.go(wantTurn,speed*0.8,0.9,dt)
        swivel.go(wantSwivel,speed,0.72,dt);lift.go(wantLift,speed,0.75,dt);tilt.go(wantTilt,speed*0.8,0.6,dt)
        height.go(wantHeight,stiff,0.52,dt);tail.go(wantTail,16,0.45,dt)
        if act == .still || act == .look || act == .crouch || act == .land || act == .sleep {walk(dt)}
        blinks(wantLid,dt)
        if clock<wagUntil {
            wag.0.v+=sin(clock*31)*15*dt;wag.1.v+=sin(clock*31+2.4)*15*dt
        }
        wag.0.go(0,24,0.35,dt);wag.1.go(0,24,0.35,dt)
        gx.go(max(-0.2,min(0.2,wantSwivel*0.32)),16,0.8,dt);gy.go(max(-0.12,min(0.14,-wantLift*0.2)),16,0.8,dt)
        if act != .fly && act != .descend {safetyFade=max(0,safetyFade-dt*(outward ? 0:1.8))}

        var p=Pose.rest(growth)
        p.body=Basis(x:body.act(V(1,0,0)),y:body.act(V(0,1,0)),z:body.act(V(0,0,1)))
        p.turn=turn.x;p.swivel=swivel.x;p.tilt=tilt.x;p.lift=lift.x
        p.height=height.x+breath;p.tail=tail.x+breath*2.4
        p.palps=(wag.0.x,wag.1.x);p.lid=sat(lid.x);p.gaze=P(gx.x,gy.x)
        p.feet=foot
        if let w=paw {
            // One front paw up, a small wave.
            let t=(clock-w.start)/1.25
            if t>=1 {paw=nil}else{
                let u=sat(t/0.22)*sat((1-t)/0.2)
                p.feet[w.leg][0]+=V((w.leg==1 ? 1:-1)*(0.10+0.13*sin(t*22))*u,0.78*u,0.12*u)
            }
        }
        pose=p
    }

    private func idle(_ swivel:inout Float,_ lift:inout Float,_ tilt:inout Float){
        if clock>nextGlance {
            glance=P(dice()*1.1-0.68,dice()*0.42-0.12);glanceUntil=clock+0.8+dice()*2.2;nextGlance=glanceUntil+1.2+dice()*4
            if dice()<0.4 {wagUntil=clock+0.5}
        }
        if clock<glanceUntil {swivel=glance.x;lift=glance.y}
        if clock>nextWag {wagUntil=clock+0.4+dice()*0.7;nextWag=clock+2.5+dice()*5}
        if clock>nextTilt {lean=(dice()-0.5)*0.34;nextTilt=clock+(lean==0 ? 4:1.6)+dice()*4;if dice()<0.45 {lean=0}}
        if clock>nextShuffle {
            nextShuffle=clock+8+dice()*9
            if dice()<0.38 {paw=(dice()<0.5 ? 0:1,clock)}else{face=0.22+(dice()-0.62)*0.8}
        }
    }
    private func blinks(_ want:Float,_ dt:Float){
        if want>0 {lid.go(want,4,1,dt);return}
        if blink<0 && clock>nextBlink && eager {blink=0;nextBlink=clock+(dice()<0.2 ? 0.34:2.4+dice()*4.2)}
        if blink>=0 {
            blink+=dt
            let t=blink
            lid.x=t<0.075 ? ease3(t/0.075):1-ease3(sat((t-0.095)/0.13));lid.v=0
            if t>0.23 {blink = -1;lid.x=0}
        }else{lid.go(0,14,1,dt)}
    }
    private func ease3(_ t:Float)->Float{let u=sat(t);return u*u*(3-2*u)}
    private func eyes(to p:P){}

    // MARK: In the air
    // It hangs beside the thread like somebody on a pole: four feet on the
    // silk, the others loose, and the face towards the room.
    private func seat(_ c:Cord)->simd_quatf{
        let r=side(c)
        let z=normalize(V(-0.50*r,0.20,0.84)),y0=normalize(V(0.16*r,1,0))
        return frame(z,y0)
    }
    private func frame(_ z:V,_ up:V)->simd_quatf{
        let x=normalize(cross(up,z)),y=cross(z,x)
        return simd_quatf(simd_float3x3(x,y,z))
    }
    private func side(_ c:Cord)->Float {c.x.x<home.x-40 ? 1:-1}
    private func basis(_ q:simd_quatf)->Basis {Basis(x:q.act(V(1,0,0)),y:q.act(V(0,1,0)),z:q.act(V(0,0,1)))}
    // Where the middle of the body is when it holds on.
    private func hold(_ c:Cord)->V{
        let p=c.at(grip),k=clingScale,r=side(c)
        return V(p.x+r*(1.30-0.22*nibble.x)*k,p.y+0.10*k,8+0.30*k)
    }
    private var nibble=Spring(0)
    private var clingScale:Float {size*0.60}
    private func leap(at c:Cord){
        // Take hold a little above the icon. A short thread is taken high up.
        grip=max(10,c.length.x-10-0.62*clingScale);gripIndex=c.index(grip+6)
        a=center;outward=true;fromBody=body;toBody=seat(c);fromScale=scale;toScale=clingScale
        b=hold(c)
        let d=simd_length(P(b.x-a.x,b.y-a.y))
        flight=0.40+d/1700;apex=26+d*0.10
        // The body turns to face the thread, and the turn becomes part of it.
        fromBody=simd_quatf(angle:turn.x,axis:V(0,1,0))*body;turn=Spring(0);face=0
        body=fromBody;safetyFade=1
        set(.fly)
    }
    private func grab(){
        set(.cling)
        guard let c=target else{return}
        // Everything it was carrying goes into the thread.
        let v=P((b.x-a.x)/flight,(b.y-a.y)/flight)
        c.push(P(max(-105,min(105,v.x*0.15)),0));height.v = -1.6
        c.held=true
        landed?(0.5)
    }
    private func follow(_ c:Cord,_ dt:Float){
        let goal=hold(c)
        if time<dt*1.5 && act == .cling {center=b}
        center+=(goal-center)*min(1,dt*30)
        let line=c.at(grip+14)-c.at(max(0,grip-14)),swing=atan2(line.x,max(1,line.y))
        body=simd_quatf(angle:swing,axis:V(0,0,1))*seat(c)
        scale=clingScale
        hug(c)
    }
    private func hug(_ c:Cord){
        let frame=basis(body),k=scale,near=side(c)>0 ? 0:1
        let origin=center-V(1,-1,1)*(frame*V(0,0.75,0))*k
        let along:[Float]=[0.62,0.20,-0.26,-0.66]
        for i in 0..<2 {for j in 0..<4 {
            let s:Float=i==1 ? 1:-1
            var goal:V
            if i==near {
                let p=c.at(max(0,min(c.length.x,grip-along[j]*k)))
                let l=frame.inv(V(p.x-origin.x,-(p.y-origin.y),10-origin.z)/k)
                goal=l-Anatomy.paw(i,j,growth)
            }else{
                // Loose legs swing a little after the rest.
                let w=Float(j)
                goal=V(-s*0.20+0.05*sin(clock*4+w),-0.20-0.05*w+0.05*sin(clock*5.2+w*1.4),0.10)
                if act == .bite && j==0 {goal+=V(-s*0.35,0.42+0.05*sin(time*30),0.25)}
            }
            foot[i][j]+=(goal-foot[i][j])*0.4
        }}
    }
    private func stretch(_ u:Float,late:Float,_ dt:Float){
        for i in 0..<2 {for j in 0..<4 {
            let s:Float=i==1 ? 1:-1
            var goal=j<2 ? V(-s*0.42,0.55-0.18*Float(j),0.62):V(-s*0.34,0.12,-0.62-0.18*Float(j-2))
            // The front legs open just before contact.
            if j<2 {goal.x+=s*0.30*late;goal.z+=0.12*late}
            if !outward && late>0 {goal=goal*(1-late)+V(s*0.10,-0.16,0.10)*late}
            foot[i][j]+=(goal*u-foot[i][j])*min(1,dt*16)
        }}
    }
    private func dangle(_ u:Float,_ dt:Float){
        for i in 0..<2 {for j in 0..<4 {
            let s:Float=i==1 ? 1:-1,w=Float(j)
            let goal=V(-s*0.24,-0.26+0.07*sin(clock*5+w*1.7+s),0.02*w)*u
            foot[i][j]+=(goal-foot[i][j])*min(1,dt*10)
        }}
    }
    private func home_(){
        let c=target;c?.held=false;target=nil;nibble=Spring(0)
        if let c,c.cut==nil {c.push(P(60,0))}
        a=center;b=rest;outward=false
        fromBody=body;toBody=simd_quatf(angle:0,axis:V(0,1,0));fromScale=scale;toScale=size
        let d=simd_length(P(b.x-a.x,b.y-a.y))
        flight=0.42+d/1500;apex=20+max(0,60-d*0.1)
        set(.fly)
    }
    private func touchdown(){
        set(.land)
        body=simd_quatf(angle:0,axis:V(0,1,0));scale=size;center=rest
        turn=Spring(0.0);face=0.22
        plant();height.v = -4.6;tail.v=2.4;tilt.v=(dice()-0.5)*1.5
        lastSeen=clock
        landed?(1)
    }

    // MARK: For drawing
    // The place of the ground point, the scale, and the body.
    func present()->(solids:[Solid],origin:V,scale:Float,lid:Float,gaze:P){
        let solids=Anatomy.solids(pose,growth)
        // Turn about the middle of the body, not about the floor.
        let c=pose.body*V(0,0.75,0)
        return (solids,V(center.x-c.x*scale,center.y+c.y*scale,center.z-c.z*scale),scale,pose.lid,pose.gaze)
    }
    var grounded:Bool {act != .fly && act != .cling && act != .bite && act != .watch && act != .descend}
    // How far it is above the board, for its shadow.
    var altitude:Float {max(0,rest.y-center.y)}
    var middle:V {center}
    // The end of the body the silk comes from.
    var spinneret:P {
        let q=pose.body*(Basis.yaw(pose.turn)*V(0,0.62,-1.7))-pose.body*V(0,0.75,0)
        return P(center.x+q.x*scale,center.y-q.y*scale)
    }
    var anchor:P {P(home.x-26,home.y-8)}
    var arrivalThread:Float {fallingThread}
    var restless:Bool {busy || clock<wagUntil || clock<glanceUntil || blink>=0 || paw != nil || pointer != nil}
}

extension Anatomy {
    // A paw at rest, before the body turns.
    static func paw(_ i:Int,_ j:Int,_ g:Growth)->V{
        let s:Float=i==1 ? 1:-1,k=Float(j),z=0.695-0.434*k,first=j==0
        let px:Float=first ? 1.311:1.486-0.035*k,pz:Float=z+(first ? 0.48:0.256-0.133*k)
        let bx:Float=first ? 1.02:1.157-0.057*k
        let v=g.pick(V(bx,first&&i==1 ? 0.17:0.127,z*0.78+(first ? 0.534:0.165)),V(px*1.037,0.136,pz),V(px,0.136,pz),V(px*1.025,0.136,pz))
        return V(v.x*s,v.y,v.z)
    }
}
