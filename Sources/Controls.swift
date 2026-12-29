import AppKit

class Flipped:NSView {override var isFlipped:Bool{true}}

final class FamilyPanel:NSPanel {
    override var canBecomeKey:Bool {true}
    var dismiss:(()->Void)?
    override func cancelOperation(_ sender:Any?){dismiss?()}
}

extension NSColor {
    static let linen=NSColor(hex:0xfff6e8)
}

// A word burnt into the beam. The one in use is set in a shallow groove.
@MainActor final class BeamWord:NSButton {
    let order:Order?
    var on=false {didSet{if on != oldValue {needsDisplay=true;setAccessibilityValue(on)}}}
    private var over=false {didSet{needsDisplay=true}}
    private let type=NSFont.rounded(12.5,.semibold)
    init(_ order:Order,x:CGFloat,_ target:AnyObject,_ action:Selector){
        self.order=order
        super.init(frame:Box(x:x,y:3,width:ceil(extent(order.label,.rounded(12.5,.semibold)).width)+20,height:23))
        title="";isBordered=false;focusRingType = .none;self.target=target;self.action=action
        setAccessibilityLabel(order.label);setAccessibilityRole(.radioButton)
    }
    // The three dots at the other end.
    init(more x:CGFloat,_ target:AnyObject,_ action:Selector){
        order=nil
        super.init(frame:Box(x:x,y:3,width:34,height:23))
        title="";isBordered=false;focusRingType = .none;self.target=target;self.action=action
        setAccessibilityLabel(Words.menu);toolTip=Words.menu
    }
    required init?(coder:NSCoder){fatalError()}
    override var isFlipped:Bool {true}
    override func updateTrackingAreas(){
        super.updateTrackingAreas();trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeAlways,.inVisibleRect,.mouseEnteredAndExited],owner:self,userInfo:nil))
    }
    override func mouseEntered(with event:NSEvent){over=true}
    override func mouseExited(with event:NSEvent){over=false}
    override func draw(_ rect:Box){
        let shape=NSBezierPath(roundedRect:bounds.insetBy(dx:0.5,dy:0.5),xRadius:11,yRadius:11)
        if on {
            NSColor(white:0,alpha:0.26).setFill();shape.fill()
            NSColor.linen.withAlphaComponent(0.13).setFill();shape.fill()
            NSColor(white:0,alpha:0.22).setStroke();shape.lineWidth=1;shape.stroke()
        }else if over {NSColor.linen.withAlphaComponent(0.08).setFill();shape.fill()}
        if window?.firstResponder===self {NSColor.linen.withAlphaComponent(0.6).setStroke();shape.lineWidth=1.5;shape.stroke()}
        let c=NSColor.linen.withAlphaComponent(on ? 1:over ? 0.92:0.74)
        if let order {
            ink(order.label,bounds.offsetBy(dx:0,dy:-1),font:type,color:NSColor(white:0,alpha:0.5),align:.center)
            ink(order.label,bounds,font:type,color:c,align:.center)
        }else{
            for i in -1...1 {ellipse(Box(x:bounds.midX-1.6+CGFloat(i)*6.5,y:bounds.midY-1.6,width:3.2,height:3.2),c)}
        }
    }
}

// Each control belongs to one choice. A mouse-down, key press or retained
// accessibility element cannot finish on a replacement control.
@MainActor final class QuitButton:NSButton {
    enum Face {case quit,quitting,retry,protected,hint}
    var face:Face = .hint
    var caption="" {didSet{needsDisplay=true}}
    var invoke:(()->Void)?
    private var over=false {didSet{needsDisplay=true}}
    init(){
        super.init(frame:Box(x:205,y:471,width:178,height:52))
        title="";isBordered=false;focusRingType = .none;target=self;action=#selector(run)
    }
    required init?(coder:NSCoder){fatalError()}
    @objc private func run(){if isEnabled {invoke?()}}
    override var isFlipped:Bool {true}
    override func updateTrackingAreas(){
        super.updateTrackingAreas();trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeAlways,.inVisibleRect,.mouseEnteredAndExited],owner:self,userInfo:nil))
    }
    override func mouseEntered(with event:NSEvent){over=true}
    override func mouseExited(with event:NSEvent){over=false}
    override func draw(_ rect:Box){
        if face == .hint || face == .protected {
            ink(caption,bounds,font:.rounded(14,.medium),color:NSColor.linen.withAlphaComponent(0.86),align:.center)
            return
        }
        // A block of pale maple let into the shelf. Once pressed it is wound
        // at both ends, as the icon is.
        let r=bounds.insetBy(dx:3,dy:4).offsetBy(dx:0,dy:isHighlighted ? 1.5:0)
        let p=NSBezierPath(roundedRect:r,xRadius:12,yRadius:12)
        let dark=NSColor(hex:0x39251c),ivory=NSColor.linen
        NSGraphicsContext.saveGraphicsState()
        let shadow=NSShadow()
        shadow.shadowBlurRadius=isHighlighted ? 1:4;shadow.shadowColor=NSColor.black.withAlphaComponent(0.35);shadow.shadowOffset=NSSize(width:0,height:-2)
        shadow.set();NSColor(hex:0x9c6237).setFill()
        NSBezierPath(roundedRect:r.offsetBy(dx:0,dy:isHighlighted ? 0.5:2),xRadius:12,yRadius:12).fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGraphicsContext.saveGraphicsState()
        p.addClip()
        NSGradient(starting:NSColor(hex:0xffdfae),ending:NSColor(hex:0xeab377))!.draw(in:r,angle:90)
        for j in 0...80 {
            let k=CGFloat(j),y=r.minY+k*0.56,w=NSBezierPath()
            w.move(to:Point(x:r.minX,y:y))
            w.curve(to:Point(x:r.maxX,y:y+sin(k)),controlPoint1:Point(x:r.midX-24,y:y+5*sin(k*0.37)),controlPoint2:Point(x:r.midX+14,y:y-4*cos(k*0.17)))
            w.lineWidth=0.23+0.16*abs(sin(k*25))
            (j%2==1 ? dark:ivory).withAlphaComponent(0.085).setStroke();w.stroke()
        }
        if !isEnabled {dark.withAlphaComponent(0.34).setFill();p.fill()}
        else if isHighlighted {dark.withAlphaComponent(0.13).setFill();p.fill()}
        else if over {ivory.withAlphaComponent(0.22).setFill();p.fill()}
        if !isEnabled {
            for (n,x) in [9,12.4,15,18.6,21.4].map({CGFloat($0)}).enumerated() {
                let lean:CGFloat=[3,-2,4,1.5,-3][n]
                for (a,b) in [(r.minX+x,lean),(r.maxX-x,-lean)] {
                    stroke([Point(x:a+0.7,y:r.minY),Point(x:a+b+0.7,y:r.maxY)],dark.withAlphaComponent(0.4),1.3)
                    stroke([Point(x:a,y:r.minY),Point(x:a+b,y:r.maxY)],ivory.withAlphaComponent(0.9),1.1)
                }
            }
        }
        ivory.withAlphaComponent(isEnabled ? 0.52:0.3).setStroke();p.lineWidth=1.5;p.stroke()
        NSGraphicsContext.restoreGraphicsState()
        if window?.firstResponder===self {
            let ring=NSBezierPath(roundedRect:r.insetBy(dx:-1.5,dy:-1.5),xRadius:13.5,yRadius:13.5)
            ivory.setStroke();ring.lineWidth=1.6;ring.stroke()
        }
        ink(caption,r,font:.rounded(17,.bold),color:isEnabled ? dark:ivory,align:.center)
    }
}

@MainActor final class SideButton:NSButton {
    var actionBlock:(()->Void)?
    var locked:Bool? {didSet{needsDisplay=true}}
    init(_ box:Box){
        super.init(frame:box)
        title="";isBordered=false;target=self;action=#selector(run)
    }
    required init?(coder:NSCoder){fatalError()}
    @objc private func run(){actionBlock?()}
    override var isFlipped:Bool {true}
    override func draw(_ rect:Box){
        if let locked {
            ellipse(bounds.insetBy(dx:4,dy:4),NSColor.linen.withAlphaComponent(locked ? 0.96:isHighlighted ? 0.24:0.12))
            guard let i=NSImage(systemSymbolName:locked ? "lock.fill":"lock.open",accessibilityDescription:nil)?.withSymbolConfiguration(.init(pointSize:15,weight:.semibold)) else{return}
            let colored=i.withSymbolConfiguration(.init(paletteColors:[locked ? NSColor(hex:0x704324):.linen])) ?? i
            Drawing.picture(colored,in:Box(x:bounds.midX-i.size.width/2,y:bounds.midY-i.size.height/2,width:i.size.width,height:i.size.height))
        }else{ink(title,bounds,font:.rounded(14,.semibold),color:NSColor.linen.withAlphaComponent(isHighlighted ? 0.6:1),align:.center)}
    }
}

@MainActor final class AgainButton:NSButton {
    private var text=""
    private var over=false {didSet{needsDisplay=true}}
    private let type=NSFont.rounded(12.5,.semibold)
    init(_ target:AnyObject,_ action:Selector){
        super.init(frame:Box(x:500,y:510,width:220,height:25))
        title="";isBordered=false;focusRingType = .none;isHidden=true;self.target=target;self.action=action
    }
    required init?(coder:NSCoder){fatalError()}
    func say(_ name:String){
        text=name;setAccessibilityLabel(text)
        if extent(text,type).width>194 {text=Words.activity}
        let w=ceil(extent(text,type).width)+26
        frame=Box(x:(610-w/2).rounded(),y:510,width:w,height:25);needsDisplay=true
    }
    override var isFlipped:Bool {true}
    override func updateTrackingAreas(){
        super.updateTrackingAreas();trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeAlways,.inVisibleRect,.mouseEnteredAndExited],owner:self,userInfo:nil))
    }
    override func mouseEntered(with event:NSEvent){over=true}
    override func mouseExited(with event:NSEvent){over=false}
    override func draw(_ rect:Box){
        let shape=NSBezierPath(roundedRect:bounds.insetBy(dx:1,dy:1),xRadius:11.5,yRadius:11.5)
        NSColor.linen.withAlphaComponent(isHighlighted ? 0.28:over ? 0.20:0.10).setFill();shape.fill()
        if window?.firstResponder===self {NSColor.linen.withAlphaComponent(0.8).setStroke();shape.lineWidth=1.2;shape.stroke()}
        ink(text,bounds,font:type,color:NSColor.linen.withAlphaComponent(over ? 1:0.86),align:.center)
    }
}

// A little paper label that hangs under whatever you point at.
@MainActor final class PaperTag:Flipped {
    private var name="",value=""
    override func hitTest(_ point:NSPoint)->NSView? {nil}
    override init(frame:Box){
        super.init(frame:frame);wantsLayer=true;alphaValue=0
        layer?.shadowOpacity=0.32;layer?.shadowRadius=5;layer?.shadowOffset=CGSize(width:0,height:-3)
        setAccessibilityElement(false)
    }
    required init?(coder:NSCoder){fatalError()}
    func say(_ name:String,_ value:String){
        guard name != self.name || value != self.value else{return}
        self.name=name;self.value=value
        let w=max(extent(name,.rounded(12,.bold)).width,extent(value,.rounded(12,.medium)).width)
        setFrameSize(NSSize(width:ceil(min(220,w))+20,height:40));needsDisplay=true
    }
    func point(at p:Point,within box:Box){
        let x=min(max(p.x-frame.width/2,box.minX+8),box.maxX-frame.width-8)
        let o=Point(x:x,y:p.y)
        if frame.origin != o {setFrameOrigin(o)}
    }
    func show(_ on:Bool){
        guard (alphaValue>0.5) != on else{return}
        NSAnimationContext.runAnimationGroup{$0.duration=on ? 0.12:0.09;animator().alphaValue=on ? 1:0}
    }
    override func draw(_ rect:Box){
        NSColor(hex:0xfbf3e4).setFill()
        NSBezierPath(roundedRect:bounds.insetBy(dx:0.5,dy:0.5),xRadius:7,yRadius:7).fill()
        let w=bounds.width
        ink(name,Box(x:8,y:4,width:w-16,height:16),font:.rounded(12,.bold),color:NSColor(hex:0x35251a),align:.center)
        ink(value,Box(x:8,y:20,width:w-16,height:15),font:.rounded(12,.medium),color:NSColor(hex:0x35251a,alpha:0.74),align:.center)
    }
}

final class Knot:Flipped {
    override func hitTest(_ point:NSPoint)->NSView? {nil}
    override func draw(_ rect:Box){
        let shackle=NSBezierPath(roundedRect:Box(x:4,y:2,width:6,height:9),xRadius:3,yRadius:3)
        let body=NSBezierPath(roundedRect:Box(x:1.5,y:7,width:11,height:8),xRadius:2,yRadius:2)
        NSColor(hex:0x36261e).setStroke();shackle.lineWidth=3.8;shackle.stroke()
        NSColor.linen.setStroke();shackle.lineWidth=1.6;shackle.stroke()
        NSColor(hex:0x36261e).setFill();body.fill();body.lineWidth=1;body.stroke()
        stroke([Point(x:7,y:10),Point(x:7,y:12)],.linen,1.4)
    }
}
