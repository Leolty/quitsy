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
    // Until somebody chooses, the first one is the answer.
    private(set) var touched=false
    private(set) var hour:Hour
    let sample:Bool
    private let icon:(Tile)->NSImage?
    private var badge:(id:Int,image:NSImage)?
    private var words=[BeamWord]()
    private var more:BeamWord!
    private var quitButton:QuitButton!
    private var againButton:AgainButton!
    private(set) var regret:(tile:Tile,until:Date)?   // the last one that quit, to open again
    private let label=PaperTag(frame:.zero)
    private let page=Answer()
    private var falling=[Int:Tile]()        // has quit, the thread isn't bitten through yet
    private(set) var leaving=[Int:Date]()   // asked to quit, still here
    private(set) var stayed=[Int:Date]()    // asked, and open all the same
    // The one written about has quit. Its words stay until its thread is down,
    // and only then is it somebody else's turn.
    private(set) var parting:(tile:Tile,next:Int?)?
    // The button does nothing before this. A second click on "nothing
    // happened" must never quit whoever comes next.
    private var armed:CFTimeInterval=0
    static let patience=Double(Cord.patience),pause=0.6,second=12.0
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

    init(snapshot:Snapshot,hour:Hour,sample:Bool,order:Order = .open,standing:Bool=false,resident:(growth:Growth,coat:Int,new:Bool),icon:@escaping (Tile)->NSImage?){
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
        quitButton=QuitButton(self,#selector(press));addSubview(quitButton)
        againButton=AgainButton(self,#selector(openAgain));addSubview(againButton)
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
    func lower(){stage?.stop();stage?.removeFromSuperview();stage=nil}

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
        // Finder is the Mac itself: always open, and can't be quit.
        let out=sample ? [:]:Prefs.leftOut
        let apps=snapshot.apps.filter{$0.canQuit && out[$0.key]==nil}
        rows=Array(order.sorted(apps).prefix(Stage.most-8))
        // Nor does the list choose somebody else while the pointer is on Quit.
        let hold=quitButton?.over==true && rows.contains{$0.id==selected}
        if parting==nil,!hold,!touched || selected==nil || !rows.contains(where:{$0.id==selected}) {selected=rows.first{leaving[$0.id]==nil}?.id ?? rows.first?.id}
        // Nobody moves up until the spider is through the thread.
        let hung=falling.isEmpty ? rows:order.sorted(rows+falling.values)
        let span=order.span(hung),shares=hung.map{Rack.share(order.score($0),span)}
        if let stage {
            stage.chosen=selected
            let spots=Rack.spots(shares)
            let list=order.marks(span),key=list.map{"\($0.label)\(Int($0.share*200))"}.joined()+"\(hung.count)"
            if key != lastMarks {lastMarks=key;stage.mark(list,beside:spots)}
            stage.hang(zip(hung,shares).map{a,s in Hang(id:a.id,key:a.key,share:s,dust:a.dust,image:{[weak self] in self?.icon(a).flatMap(Self.trimmed)})},opening:opening)
        }
        words.forEach{$0.on=$0.order==order}
        settle()
    }
    var subject:Tile? {parting?.tile ?? rows.first{$0.id==selected}}
    var face:QuitButton.Face {quitButton.face}
    var canPress:Bool {!quitButton.isHidden && !quitButton.resting}
    private func settle(){
        let a=subject
        stage?.fading=Set(leaving.keys).union(falling.keys)
        quitButton.isHidden=a==nil
        if let r=regret,r.until<=Date() {regret=nil}
        if let r=regret {againButton.say(r.tile.name)}
        againButton.isHidden=regret==nil
        if let a {
            let waiting=leaving[a.id] != nil || parting != nil
            quitButton.face=waiting ? .quitting:stayed[a.id] != nil ? .show:.quit
            quitButton.resting=waiting || CACurrentMediaTime()<armed
            quitButton.isHidden=parting != nil
            quitButton.setAccessibilityLabel(waiting ? Words.quitting:stayed[a.id] != nil ? Words.bring(a.name):Words.quitLabel(a))
            quitButton.setAccessibilityEnabled(!quitButton.resting)
            let w=extent(Words.big(a,order),Self.bigFont).width
            let to=Point(x:max(196,26+ceil(w)+28),y:481)
            if window != nil,!snapshot.reduce,quitButton.frame.origin != to {
                NSAnimationContext.runAnimationGroup{$0.duration=0.22;$0.timingFunction=CAMediaTimingFunction(controlPoints:0.2,0.9,0.3,1);quitButton.animator().setFrameOrigin(to)}
            }else{quitButton.setFrameOrigin(to)}
        }
        page.needsDisplay=true
        spoken=nil
    }

    // MARK: The words
    static let bigFont=NSFont.rounded(36,.bold)
    private(set) var reading=("","","")
    private func compose(){
        guard let a=subject else{reading=("","",snapshot.apps.contains(where:\.canQuit) ? Words.allLeftOut:Words.noApps);return}
        var line:String
        if let n=notice,n.until>Date() {line=n.text}
        else if parting != nil {line=Words.hasQuit(a.name)}
        else if leaving[a.id] != nil {line=Words.requested}
        else if stayed[a.id] != nil {line=Words.refused(with:stayed.count-1)}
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
            line(1){ink(reading.1,Box(x:25,y:476,width:420,height:44),font:Self.bigFont,color:.linen)}
        }
        line(2){ink(reading.2,Box(x:26,y:521,width:470,height:20),font:.rounded(13.5,.medium),color:NSColor.linen.withAlphaComponent(0.84))}
        let up=sample ? Words.sampleNote+" · "+Words.uptime(snapshot.days):Words.uptime(snapshot.days)
        if regret==nil {ink(up,Box(x:500,y:512,width:220,height:20),font:.rounded(12.5,.medium),color:NSColor.linen.withAlphaComponent(0.74),align:.center)}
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
    func refresh(_ data:Snapshot){
        let before=rows
        snapshot=data
        let here=Set(data.apps.map(\.id))
        for a in before where !here.contains(a.id) {
            let mine=leaving.removeValue(forKey:a.id) != nil || stayed.removeValue(forKey:a.id) != nil
            if mine,again != nil {regret=(a,Date().addingTimeInterval(Self.second));after(Self.second+0.05){$0.settle()}}
            if mine,parting==nil,selected==a.id {
                let i=before.firstIndex{$0.id==a.id} ?? 0,free:(Tile)->Bool={here.contains($0.id) && self.leaving[$0.id]==nil}
                parting=(a,i==0 ? nil:before[(i+1)...].first(where:free)?.id ?? before[..<i].last(where:free)?.id)
                tell(Words.hasQuit(a.name));turned = -1
                // The spider lets go of the words, but never keeps them for long.
                after(4){$0.part(a.id)}
            }else if mine,leaving[selected ?? -1]==nil,parting==nil {say(Words.hasQuit(a.name))}
            if mine,let c=stage?.cord(a.id),stage?.expected.contains(a.id)==true,stage?.resident.minds(c)==true {falling[a.id]=a}
            else if parting?.tile.id==a.id {after(1.1){$0.part(a.id)}}
            stage?.release(a.id)
        }
        // Seen in front: whatever it was asking has been answered or not.
        for a in data.apps where a.front && before.contains(where:{$0.id==a.id && !$0.front}) {stayed[a.id]=nil}
        weigh()
        arrange()
    }
    // Whoever hasn't gone by now stays for the time being.
    private func weigh(){
        for (id,when) in leaving where Date().timeIntervalSince(when)>=Self.patience {remain(id)}
        for (id,when) in stayed where Date().timeIntervalSince(when)>90 {stayed[id]=nil}
    }
    private func remain(_ id:Int){
        leaving[id]=nil;stayed[id]=Date();stage?.spare(id)
        if selected==id {notice=nil;tell(Words.refused())}
        else {mention()}
    }
    // Somebody else is chosen, and one that was asked before is still open.
    private func mention(){
        guard parting==nil,let s=selected,stayed[s]==nil,leaving[s]==nil,let last=stayed.max(by:{$0.value<$1.value}),Date().timeIntervalSince(last.value)<12,let a=rows.first(where:{$0.id==last.key}) else{return}
        say(Words.refused(a.name),for:6)
    }
    private func bitten(_ id:Int){
        guard falling.removeValue(forKey:id) != nil else{return}
        DispatchQueue.main.async{[weak self] in self?.arrange()}
        after(0.7){$0.part(id)}
    }
    // Now somebody else's turn.
    private func part(_ id:Int){
        guard let p=parting,p.tile.id==id else{return}
        parting=nil;notice=nil
        if let n=p.next,rows.contains(where:{$0.id==n}) {selected=n;touched=true}else{selected=nil;touched=false}
        rest();arrange();turn();mention()
    }
    private func rest(){
        armed=CACurrentMediaTime()+Self.pause
        after(Self.pause+0.02){$0.settle()}
    }
    private func after(_ s:Double,_ what:@escaping (Home)->Void){
        DispatchQueue.main.asyncAfter(deadline:.now()+s){[weak self] in if let self {what(self)}}
    }
    func setResident(_ r:(growth:Growth,coat:Int,new:Bool)){
        resident=r;stage?.change(r.growth,coat:r.coat)
    }
    func setHour(_ h:Hour){hour=h;stage?.setHour(h);page.needsDisplay=true}
    func sort(_ next:Order){
        guard next != order else{return}
        order=next;touched=false;selected=nil;notice=nil;parting=nil;turn()
        arrange()
    }
    func select(_ id:Int){
        guard rows.contains(where:{$0.id==id}) else{return}
        if id != selected {turn()}
        // Chosen on purpose, so the button is ready at once.
        parting=nil;selected=id;touched=true;notice=nil;armed=0;stage?.pick(id);settle()
        if let a=subject {NSAccessibility.post(element:NSApp as Any,notification:.announcementRequested,userInfo:[.announcement:Words.detail(a),.priority:NSAccessibilityPriorityLevel.medium.rawValue])}
    }
    // The button. While an app is quitting, and just after, clicks land here
    // and do nothing.
    @objc func press(){
        guard let a=subject else{return}
        if leaving[a.id] != nil || parting != nil {return}
        guard CACurrentMediaTime()>=armed else{rest();return}
        if stayed[a.id] != nil {stayed[a.id]=nil;bring?(a);settle();return}
        askQuit()
    }
    @objc func askQuit(){
        guard parting==nil,let a=subject,leaving[a.id]==nil else{return}
        // It stays chosen until it has gone, so nothing changes under the pointer.
        selected=a.id;touched=true;notice=nil;stayed[a.id]=nil
        leaving[a.id]=Date()
        stage?.chosen=a.id;stage?.send(a.id)
        guard quit?(a)==true else{remain(a.id);settle();return}
        tell(Words.requested);settle()
        if watching==nil {
            // macOS says when an app has gone, but not when it only leaves the Dock.
            watching=Timer.scheduledTimer(withTimeInterval:0.5,repeats:true){[weak self] t in MainActor.assumeIsolated{
                guard let self,!self.leaving.isEmpty else{t.invalidate();self?.watching=nil;return}
                self.look?()
            }}
        }
    }
    @objc func openAgain(){
        guard let r=regret else{return}
        regret=nil
        say(again?(r.tile)==true ? Words.opening(r.tile.name):Words.lost(r.tile.name));settle()
    }
    private var watching:Timer?
    var look:(()->Void)?
    // For tests: the pointer rests on the button.
    func hover(_ on:Bool){quitButton.over=on}
    @objc private func ask(_ b:BeamWord){if let o=b.order {asked?(o)}}
    @objc private func menuAction(){openMenu?(more)}

    // MARK: Pointing
    private func follow(){
        if turned>=0 {page.needsDisplay=true;if CACurrentMediaTime()-turned>0.4 {turned = -1}}
        guard let stage,let id=stage.hot,let c=stage.cord(id),let a=rows.first(where:{$0.id==id}) else{label.show(false);return}
        label.say(a.name,leaving[id] != nil ? Words.quitting:stayed[id] != nil ? Words.stayed:Words.tag(a,order))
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
        guard let id=stage?.at(p) else{return}
        select(id)
        if event.clickCount==2,let a=subject {bring?(a)}
    }
    override func rightMouseDown(with event:NSEvent){
        guard let id=stage?.at(convert(event.locationInWindow,from:nil)) else{return}
        select(id)
        guard let a=subject else{return}
        let m=NSMenu();m.autoenablesItems=false
        m.addItem(withTitle:Words.bring(a.name),action:#selector(bringIt),keyEquivalent:"").target=self
        if !sample,leaveOut != nil {m.addItem(withTitle:Words.leaveOut(a.name),action:#selector(leaveItOut),keyEquivalent:"").target=self}
        m.addItem(.separator())
        m.addItem(withTitle:Words.quitLabel(a),action:#selector(askQuit),keyEquivalent:"").target=self
        NSMenu.popUpContextMenu(m,with:event,for:self)
    }
    @objc private func leaveItOut(){if let a=subject {leaveOut?(a)}}
    @objc private func bringIt(){if let a=subject {bring?(a)}}
    override var acceptsFirstResponder:Bool {true}
    override func keyDown(with event:NSEvent){
        guard let i=rows.firstIndex(where:{$0.id==(parting == nil ? selected:parting?.next ?? rows.first?.id)}) else{super.keyDown(with:event);return}
        switch event.keyCode {
        case 123,126:select(rows[max(0,i-1)].id)
        case 124,125:select(rows[min(rows.count-1,i+1)].id)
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
            e.setAccessibilityLabel(Words.detail(a)+(a.id==selected ? ", selected":""))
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
        let all:[Any]=words+threads+[text,quitButton as Any]+(regret==nil ? []:[againButton as Any])+[more as Any]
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
