import AppKit

// The whole app: one wall, one size. What hangs lowest is the answer, and the
// answer is written underneath.
@MainActor final class Home:Flipped {
    static let size=Stage.size
    private(set) var stage:Stage?
    private(set) var snapshot:Snapshot
    private(set) var order:Order
    private(set) var rows=[Tile]()
    private(set) var selected:Int?
    // The answer and permission to quit are deliberately separate.
    private var focus:Int?
    // What has just left keeps its words until something is chosen. Nobody
    // moves up into its place.
    private var gone:(tile:Tile,line:String)?
    private var retry=false
    private var epoch=0
    private struct ActionIdentity:Equatable {
        let id:Int?
        let epoch:Int
        let face:QuitButton.Face
    }
    private var controls:ActionIdentity?
    private var lockButton:SideButton!,showButton:SideButton!
    private var knots=[Int:Knot]()
    let requests:Requests
    private(set) var hour:Hour
    let sample:Bool
    private let icon:(Tile)->NSImage?
    private var badge:(id:Int,image:NSImage)?
    private var words=[BeamWord]()
    private var more:BeamWord!
    private var quitButton:QuitButton!
    private var againButton:AgainButton!
    private let label=PaperTag(frame:.zero)
    private let page=Answer()
    private var falling=[Int:Tile]()        // has quit, the thread isn't bitten through yet
    private var notice:(text:String,until:Date)?
    private var lastMarks=""
    private var resident:(growth:Growth,coat:Int,new:Bool)
    private let standing:Bool               // in a window of its own, not under the menu bar
    private var turned:CFTimeInterval = -1   // when the words last changed to somebody else
    var leaveOut:((Tile)->Void)?
    var quit:((Tile)->Bool)?
    var bring:((Tile)->Void)?
    var again:((Tile)->Bool)?
    var asked:((Order)->Void)?
    var openMenu:((NSView)->Void)?

    init(snapshot:Snapshot,hour:Hour,sample:Bool,order:Order = .open,standing:Bool=false,requests:Requests,resident:(growth:Growth,coat:Int,new:Bool),icon:@escaping (Tile)->NSImage?){
        self.requests=requests;requests.observe(snapshot.apps)
        self.snapshot=snapshot;self.hour=hour;self.sample=sample;self.icon=icon;self.resident=resident;self.order=order;self.standing=standing
        super.init(frame:Box(origin:.zero,size:Self.size))
        wantsLayer=true;layer?.cornerRadius=standing ? 0:14;layer?.cornerCurve = .continuous;layer?.masksToBounds=true
        layer?.backgroundColor=NSColor(hex:hour == .window ? 0x7f8f80:hour == .sun ? 0x7a5637:0x2a2532).cgColor
        page.frame=bounds;addSubview(page);page.paint={[weak self] in self?.write()}
        // The three buttons of a window sit on the beam too.
        var x:CGFloat=standing ? 84:14
        for o in Order.asked {
            let w=BeamWord(o,x:x,self,#selector(ask(_:)));w.on=o==order;addSubview(w);words.append(w);x=w.frame.maxX+2
        }
        more=BeamWord(more:760-46,self,#selector(menuAction));addSubview(more)
        againButton=AgainButton(self,#selector(activity));addSubview(againButton)
        addSubview(label)
        arrange(opening:true)
    }
    required init?(coder:NSCoder){fatalError()}

    // The picture needs the graphics chip to be ready. Words don't wait for it.
    func raise(){
        guard stage==nil,let s=Stage(hour:hour,growth:resident.growth,coat:resident.coat) else{return}
        s.reduce=snapshot.reduce
        stage=s
        s.frame=bounds
        addSubview(s,positioned:.below,relativeTo:page)
        s.moved={[weak self] in self?.follow()}
        s.dropped={[weak self] in self?.bitten($0)}
        arrange(opening:true)
        if resident.new && !snapshot.reduce {s.resident.arrive()}
        s.begin()
    }
    func lower(){clearChoice();controls=nil;watching?.invalidate();watching=nil;stage?.stop();stage?.removeFromSuperview();stage=nil}

    // MARK: What is where
    // Only the one that is written about is kept in full size.
    private func picture(_ a:Tile)->NSImage? {
        if let b=badge,b.id==a.id {return b.image}
        badge=icon(a).map{(a.id,$0)}
        return badge?.image
    }
    // App icons carry a clear margin. Threads should be tied to what you see.
    static func trimmed(_ image:NSImage)->CGImage? {
        var r=CGRect(x:0,y:0,width:80,height:80)
        guard let g=image.cgImage(forProposedRect:&r,context:nil,hints:nil) else{return nil}
        let n=64
        guard let c=CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:n,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.alphaOnly.rawValue) else{return g}
        c.draw(g,in:CGRect(x:0,y:0,width:n,height:n))
        guard let p=c.data?.assumingMemoryBound(to:UInt8.self) else{return g}
        var x0=n,x1 = -1,y0=n,y1 = -1
        for y in 0..<n {for x in 0..<n where p[y*c.bytesPerRow+x]>110 {x0=min(x0,x);x1=max(x1,x);y0=min(y0,y);y1=max(y1,y)}}
        guard x1>x0,y1>y0 else{return g}
        // Keep it square, and centred on its own shape.
        let k=CGFloat(g.width)/CGFloat(n),side=min(CGFloat(g.width),CGFloat(max(x1-x0,y1-y0)+2)*k)
        let cx=CGFloat(x0+x1+1)/2*k,cy=CGFloat(y0+y1+1)/2*k
        let box=CGRect(x:min(max(0,cx-side/2),CGFloat(g.width)-side),y:min(max(0,cy-side/2),CGFloat(g.height)-side),width:side,height:side)
        return g.cropping(to:box.integral) ?? g
    }
    private func arrange(opening:Bool=false){
        let out=sample ? [:]:Prefs.leftOut
        let apps=snapshot.apps.filter{$0.docked && $0.canQuit && out[$0.key]==nil}
        rows=Array(order.sorted(apps).prefix(Stage.most-8))
        if let selected,!rows.contains(where:{$0.id==selected}) {clearChoice()}
        if let focus,!rows.contains(where:{$0.id==focus}) {self.focus=nil}
        let hung=falling.isEmpty ? rows:order.sorted(rows+falling.values)
        let span=order.span(hung),shares=hung.map{Rack.share(order.score($0),span)}
        if let stage {
            stage.chosen=selected
            let spots=Rack.spots(shares)
            let list=order.marks(span),key=list.map{"\($0.label)\(Int($0.share*200))"}.joined()+"\(hung.count)"
            if key != lastMarks {lastMarks=key;stage.mark(list,beside:spots)}
            stage.hang(zip(hung,shares).map{a,s in Hang(id:a.id,key:a.key,share:s,dust:a.dust,image:{[weak self] in self?.icon(a).flatMap(Self.trimmed)})},opening:opening)
            for id in requests.pending.keys {stage.waiting(id,slow:requests.pending[id]?.slow==true)}
        }
        words.forEach{$0.on=$0.order==order}
        settle()
    }
    var subject:Tile? {
        if let id=selected ?? focus {if let a=rows.first(where:{$0.id==id}) {return a}}
        else if let gone {return gone.tile}
        return rows.first
    }
    var face:QuitButton.Face {quitButton.face}
    var canPress:Bool {!quitButton.isHidden && quitButton.isEnabled}
    private func settle(){
        stage?.fading=Set(requests.pending.keys).union(falling.keys)
        againButton.isHidden=requests.pending.isEmpty && requests.recent.isEmpty && requests.background.isEmpty
        if !requests.pending.isEmpty {
            againButton.say(Words.waiting(requests.pending.count,recent:!requests.recent.isEmpty))
        }else if let a=requests.recent.first {
            againButton.say(requests.recent.count==1 && requests.background.isEmpty ? Words.again(a.name):Words.activity)
        }else if !requests.background.isEmpty {againButton.say(Words.activity)}
        let a=subject,waiting=a.flatMap{requests.pending[$0.id]}
        let locked=a.map(requests.locked) ?? false
        let chosen=selected != nil
        let show=chosen || waiting != nil
        let face:QuitButton.Face
        if locked && show {face = .protected}
        else if waiting != nil {face = chosen && retry ? .retry:.quitting}
        else {face = chosen ? .quit:.hint}
        let identity=ActionIdentity(id:a?.id,epoch:epoch,face:face)
        if controls != identity {
            controls=identity
            quitButton?.invoke=nil;quitButton?.removeFromSuperview()
            showButton?.actionBlock=nil;showButton?.removeFromSuperview()
            lockButton?.actionBlock=nil;lockButton?.removeFromSuperview()
            let q=QuitButton(),lock=SideButton(Box(x:386,y:475,width:44,height:44)),bring=SideButton(Box(x:433,y:475,width:56,height:44))
            quitButton=q;lockButton=lock;showButton=bring
            for v in [q as NSButton,lock,bring] {addSubview(v)}
            q.face=face;q.isHidden=a==nil;q.isEnabled=face == .quit || face == .retry
            lock.isHidden = !chosen || waiting != nil
            bring.isHidden = !show
            if let a {
                let full=Words.quitLabel(a)
                switch face {
                case .hint:q.caption=Words.choose
                case .quitting:q.caption=waiting?.slow==true ? Words.stayed:Words.quitting
                case .protected:q.caption=Words.protectedName
                case .retry:q.caption=Words.retry
                case .quit:q.caption=extent(full,.rounded(17,.bold)).width<=140 ? full:Words.quitApp
                }
                q.setAccessibilityLabel(face == .quit ? full:q.caption+" "+a.name)
                q.invoke={ [weak self] in self?.dispatch(a,id:identity) }
                lock.locked=locked;lock.toolTip=Words.protection(a,locked);lock.setAccessibilityLabel(lock.toolTip)
                lock.actionBlock={ [weak self] in guard let self,self.controls==identity else{return};self.toggleProtection(a) }
                bring.title=Words.show;bring.setAccessibilityLabel(Words.bring(a.name))
                bring.actionBlock={ [weak self] in guard let self,self.controls==identity else{return};self.bring?(a) }
            }
        }
        if face == .quitting {quitButton.caption=waiting?.slow==true ? Words.stayed:Words.quitting;quitButton.setAccessibilityLabel(quitButton.caption+" "+(a?.name ?? ""))}
        updateLocks()
        spoken=nil
        page.needsDisplay=true
        if watching==nil,requests.pending.values.contains(where:{!$0.slow}) {
            watching=Timer.scheduledTimer(withTimeInterval:0.5,repeats:true){[weak self] timer in MainActor.assumeIsolated{
                guard let self else{timer.invalidate();return}
                self.look?()
                if !self.requests.pending.values.contains(where:{!$0.slow}) {timer.invalidate();self.watching=nil}
            }}
        }
    }

    private func updateLocks(){
        let ids=Set(rows.filter(requests.locked).map(\.id))
        for (id,view) in knots where !ids.contains(id) {view.removeFromSuperview();knots[id]=nil}
        for id in ids where knots[id]==nil {
            let v=Knot(frame:Box(x:0,y:0,width:14,height:16))
            v.setAccessibilityElement(false);addSubview(v,positioned:.below,relativeTo:label);knots[id]=v
        }
        positionLocks()
    }
    private func positionLocks(){
        for (id,v) in knots {
            guard let c=stage?.cord(id) else{v.isHidden=true;continue}
            v.isHidden=false
            let point=Point(x:CGFloat(c.end.x)-7,y:CGFloat(c.end.y)-10)
            if v.frame.origin != point {v.setFrameOrigin(point)}
        }
    }

    // MARK: The words
    static let bigFont=NSFont.rounded(36,.bold)
    private(set) var reading=("","","")
    private func compose(){
        let message=notice.flatMap{$0.until>Date() ? $0.text:nil}
        guard let a=subject else{reading=("","",message ?? (snapshot.apps.contains{$0.canQuit && $0.docked} ? Words.allLeftOut:Words.noApps));return}
        var line:String
        if let message {line=message}
        else if let gone,gone.tile.id==a.id {line=gone.line}
        else if let r=requests.pending[a.id] {line=r.slow ? Words.refused(a.name):Words.requested}
        else{
            line=Words.fact(a,order)
            if a.id==rows.first?.id,order.score(a)>0 {
                let top=order.score(a),ties=rows.dropFirst().prefix{order.score($0)==top}.map(\.name)
                line=Words.first(order,with:order == .open || order == .last ? ties:[])+" "+line
            }
        }
        reading=(a.name,Words.big(a,order),line)
    }
    private func write(){
        compose()
        let soft=NSShadow();soft.shadowColor=NSColor(white:0,alpha:0.35);soft.shadowBlurRadius=3;soft.shadowOffset=NSSize(width:0,height:-1)
        // Somebody else: the words rise into place, one line after another.
        let since=turned<0 ? 1:CACurrentMediaTime()-turned
        func line(_ n:Double,_ draw:()->Void){
            let u=max(0,min(1,(since-n*0.045)/0.24)),k=CGFloat(1-pow(1-u,3))
            guard let g=NSGraphicsContext.current?.cgContext,k<1 else{draw();return}
            g.saveGState();g.setAlpha(k);g.translateBy(x:0,y:(1-k)*9);g.beginTransparencyLayer(auxiliaryInfo:nil)
            draw();g.endTransparencyLayer();g.restoreGState()
        }
        NSGraphicsContext.saveGraphicsState();soft.set()
        if let a=subject {
            line(0){
                if let i=picture(a) {Self.icon(i,in:Box(x:25,y:456,width:22,height:22))}
                ink(reading.0,Box(x:54,y:455,width:360,height:23),font:.rounded(16,.semibold),color:.linen)
            }
            line(1){
                // Beside the button there is room for a short word.
                let text=reading.1.replacingOccurrences(of:"About ",with:"~")
                let width=extent(text,Self.bigFont).width
                let size=min(36,36*172/max(1,width))
                ink(text,Box(x:25,y:476,width:176,height:44),font:.rounded(size,.bold),color:.linen)
            }
        }
        line(2){ink(reading.2,Box(x:26,y:521,width:470,height:20),font:.rounded(13.5,.medium),color:NSColor.linen.withAlphaComponent(0.84))}
        let up=sample ? Words.sampleNote+" · "+Words.uptime(snapshot.days):Words.uptime(snapshot.days)
        if againButton.isHidden {ink(up,Box(x:500,y:512,width:220,height:20),font:.rounded(12.5,.medium),color:NSColor.linen.withAlphaComponent(0.74),align:.center)}
        NSGraphicsContext.restoreGraphicsState()
    }
    private func turn(){if !snapshot.reduce && window != nil {turned=CACurrentMediaTime()}}
    private static func icon(_ i:NSImage,in b:Box){Drawing.picture(i,in:b.insetBy(dx:-b.width*0.1,dy:-b.height*0.1))}
    func say(_ text:String,for s:Double=3.2){
        notice=(text,Date().addingTimeInterval(s));page.needsDisplay=true
        tell(text)
        DispatchQueue.main.asyncAfter(deadline:.now()+s+0.1){[weak self] in self?.page.needsDisplay=true}
    }
    private func tell(_ text:String){
        page.needsDisplay=true
        NSAccessibility.post(element:NSApp as Any,notification:.announcementRequested,userInfo:[.announcement:text,.priority:NSAccessibilityPriorityLevel.medium.rawValue])
    }

    // MARK: Changes
    // A presentation can end without a process ending. Use the complete
    // inventory for results, then decide what should still hang on the wall.
    func refresh(_ data:Snapshot){
        let before=rows
        snapshot=data
        let results=requests.observe(data.apps)
        let here=Set(data.apps.map(\.id))
        for a in before where !here.contains(a.id) {
            if let c=stage?.cord(a.id),stage?.expected.contains(a.id)==true,stage?.resident.minds(c)==true {falling[a.id]=a}
            stage?.release(a.id)
        }
        var left:(tile:Tile,line:String)?
        for result in results {
            let (a,line)={switch result {case .background(let a):(a,Words.background(a.name));case .exited(let a):(a,Words.hasQuit(a.name))}}()
            if (focus==nil || focus==a.id) && (selected==nil || selected==a.id) {left=(a,line)}
        }
        arrange()
        if let left {clearChoice();notice=nil;gone=left;settle();tell(left.line)}
    }
    private func bitten(_ id:Int){
        guard falling.removeValue(forKey:id) != nil else{return}
        DispatchQueue.main.async{[weak self] in self?.arrange()}
    }
    func setResident(_ r:(growth:Growth,coat:Int,new:Bool)){
        resident=r;stage?.change(r.growth,coat:r.coat)
    }
    func setHour(_ h:Hour){hour=h;stage?.setHour(h);page.needsDisplay=true}
    private func clearChoice(){
        epoch+=1;selected=nil;focus=nil;gone=nil;retry=false;stage?.chosen=nil
    }
    func sort(_ next:Order){
        guard next != order else{return}
        order=next;clearChoice();notice=nil;turn();arrange()
    }
    func select(_ id:Int){
        guard rows.contains(where:{$0.id==id}) else{return}
        if subject?.id != id {turn()}
        clearChoice();notice=nil
        if let request=requests.pending[id],!request.slow {focus=id}
        else{selected=id;retry=requests.pending[id] != nil}
        stage?.pick(selected);settle()
        if let a=subject {tell(Words.detail(a))}
    }
    func toggleProtection(_ a:Tile){
        guard selected==a.id,requests.pending[a.id]==nil else{return}
        requests.toggle(a);epoch+=1;settle()
        tell(requests.locked(a) ? Words.protectedName:Words.protection(a,false))
    }
    func press(){if canPress {quitButton.invoke?()}}
    func askQuit(){press()}
    private func dispatch(_ a:Tile,id:ActionIdentity){
        guard controls==id,selected==a.id,canPress,!requests.locked(a),a.canQuit,
              rows.contains(where:{$0.id==a.id && $0.key==a.key && $0.process==a.process}),
              requests.pending[a.id]==nil || (retry && requests.pending[a.id]?.slow==true) else{return}
        clearChoice();focus=a.id;notice=nil
        requests.begin(a)
        guard quit?(a)==true else{
            requests.failed(a.id);stage?.spare(a.id);say(Words.failed(a.name));settle();return
        }
        stage?.send(a.id);tell(Words.requested);settle()
    }
    func openAgain(){
        if let a=requests.recent.first {reopen(a)}
    }
    private func reopen(_ a:Tile){
        guard requests.recent.contains(where:{$0.id==a.id}) else{return}
        let sent=again?(a)==true
        if sent {requests.reopened(a.id);if gone?.tile.id==a.id {gone=nil}}
        if selected==nil {say(sent ? Words.opening(a.name):Words.lost(a.name))}
        settle()
    }
    @objc private func activity(){
        if requests.pending.isEmpty,requests.background.isEmpty,requests.recent.count==1,
           let a=requests.recent.first,extent(Words.again(a.name),.rounded(12.5,.semibold)).width<=194 {
            reopen(a);return
        }
        let m=NSMenu();m.autoenablesItems=false
        for r in requests.pending.values.sorted(by:{$0.started<$1.started}) {
            item(m,Words.bring(r.tile.name)+" · "+(r.slow ? Words.stayed:Words.quitting),r.tile,#selector(showItem(_:)))
        }
        for a in requests.background.values {item(m,Words.background(a.name),a,nil)}
        if !m.items.isEmpty && !requests.recent.isEmpty {m.addItem(.separator())}
        for a in requests.recent {item(m,Words.again(a.name),a,#selector(reopenItem(_:)))}
        m.popUp(positioning:nil,at:Point(x:0,y:againButton.bounds.height),in:againButton)
    }
    private func item(_ menu:NSMenu,_ title:String,_ a:Tile,_ action:Selector?) {
        let i=menu.addItem(withTitle:title,action:action,keyEquivalent:"")
        i.target=self;i.representedObject=a;i.isEnabled=action != nil
    }
    @objc private func reopenItem(_ item:NSMenuItem){if let a=item.representedObject as? Tile {reopen(a)}}
    @objc private func showItem(_ item:NSMenuItem){if let a=item.representedObject as? Tile {bring?(a)}}
    private var watching:Timer?
    var look:(()->Void)?
    @objc private func ask(_ b:BeamWord){if let o=b.order {asked?(o)}}
    @objc private func menuAction(){openMenu?(more)}

    // MARK: Pointing
    private func follow(){
        positionLocks()
        if turned>=0 {page.needsDisplay=true;if CACurrentMediaTime()-turned>0.4 {turned = -1}}
        guard let stage,let id=stage.hot,let c=stage.cord(id),let a=rows.first(where:{$0.id==id}) else{label.show(false);return}
        label.say(a.name,requests.pending[id].map{$0.slow ? Words.stayed:Words.quitting} ?? Words.tag(a,order))
        label.point(at:Point(x:CGFloat(c.center.x),y:CGFloat(c.center.y+c.wideNow/2)+9),within:bounds)
        label.show(true)
    }
    override func updateTrackingAreas(){
        super.updateTrackingAreas();trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeAlways,.inVisibleRect,.mouseEnteredAndExited,.mouseMoved],owner:self,userInfo:nil))
    }
    override func mouseMoved(with event:NSEvent){point(convert(event.locationInWindow,from:nil))}
    override func mouseExited(with event:NSEvent){stage?.pointer(nil,over:nil);label.show(false)}
    func point(_ p:Point){stage?.pointer(p,over:stage?.at(p))}
    override func mouseDown(with event:NSEvent){
        let p=convert(event.locationInWindow,from:nil)
        window?.makeFirstResponder(self)
        if let a=subject,Box(x:21,y:451,width:min(395,42+extent(a.name,.rounded(16,.semibold)).width),height:24).contains(p) {select(a.id);return}
        guard p.y<410,let id=stage?.at(p) else{return}
        select(id)
        if event.clickCount==2,let a=subject {bring?(a)}
    }
    override func rightMouseDown(with event:NSEvent){
        let p=convert(event.locationInWindow,from:nil)
        guard p.y<410,let id=stage?.at(p) else{return}
        let menu=context(for:id)
        NSMenu.popUpContextMenu(menu,with:event,for:self)
    }
    func context(for id:Int)->NSMenu {
        select(id)
        let m=NSMenu();m.autoenablesItems=false
        guard let a=subject,a.id==id else{return m}
        item(m,Words.bring(a.name),a,#selector(showItem(_:)))
        if !sample,leaveOut != nil {item(m,Words.leaveOut(a.name),a,#selector(leaveItOut(_:)))}
        if canPress,let controls {
            m.addItem(.separator())
            let i=m.addItem(withTitle:Words.quitLabel(a),action:#selector(menuQuit(_:)),keyEquivalent:"")
            i.target=self;i.representedObject=(a,controls)
        }
        return m
    }
    @objc private func menuQuit(_ i:NSMenuItem){
        if let (a,id)=i.representedObject as? (Tile,ActionIdentity) {dispatch(a,id:id)}
    }
    @objc private func leaveItOut(_ i:NSMenuItem){if let a=i.representedObject as? Tile {leaveOut?(a)}}
    override var acceptsFirstResponder:Bool {true}
    override func keyDown(with event:NSEvent){
        guard !rows.isEmpty else{super.keyDown(with:event);return}
        let i=rows.firstIndex{$0.id==selected} ?? -1
        switch event.keyCode {
        case 123,126:select(rows[max(0,i-1)].id)
        case 124,125:select(rows[min(rows.count-1,i+1)].id)
        case 36,76:if !event.isARepeat && event.modifierFlags.intersection([.command,.control,.option,.shift]).isEmpty {press()}
        case 18,19,20,21:asked?(Order.asked[[18:0,19:1,20:2,21:3][Int(event.keyCode)]!])
        default:super.keyDown(with:event)
        }
    }

    // MARK: Spoken
    // Each app is there to be found and pressed, in the order it hangs.
    private final class Spoken:NSAccessibilityElement {
        var press:(()->Void)?
        override func accessibilityPerformPress()->Bool {press?();return true}
    }
    private var spoken:[Any]?
    override func isAccessibilityElement()->Bool {false}
    override func accessibilityChildren()->[Any]? {
        if let spoken {return spoken}
        let threads:[Any]=rows.map{a in
            let e=Spoken()
            e.setAccessibilityRole(.button);e.setAccessibilityParent(self)
            e.setAccessibilityLabel(Words.detail(a)+(requests.locked(a) ? ", "+Words.protectedName:"")+(a.id==selected ? ", selected":""))
            if let c=stage?.cord(a.id),let w=window {
                let s=CGFloat(c.wideNow),b=Box(x:CGFloat(c.center.x)-s/2,y:CGFloat(c.center.y)-s/2,width:s,height:s)
                e.setAccessibilityFrame(w.convertToScreen(convert(b,to:nil)))
            }
            e.press={[weak self] in self?.select(a.id)}
            return e
        }
        compose()
        let text=Spoken();text.setAccessibilityRole(.staticText);text.setAccessibilityParent(self)
        text.setAccessibilityValue([reading.0,reading.1,reading.2,Words.uptime(snapshot.days)].joined(separator:". "))
        if let w=window {text.setAccessibilityFrame(w.convertToScreen(convert(Box(x:20,y:452,width:480,height:92),to:nil)))}
        let actions:[NSButton]=[quitButton,lockButton,showButton,againButton]
        let all:[Any]=words+threads+[text]+actions.filter{!$0.isHidden}+[more as Any]
        spoken=all
        return all
    }

    final class Answer:Flipped {
        var paint:(()->Void)?
        override func draw(_ rect:Box){paint?()}
        override func hitTest(_ p:NSPoint)->NSView? {nil}
        override func isAccessibilityElement()->Bool {false}
    }
}
