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

@MainActor final class QuitButton:NSButton {
    enum Face {case quit,quitting,show}
    var face=Face.quit {didSet{if face != oldValue {needsDisplay=true}}}
    // It still takes clicks while it rests, so that they land nowhere else.
    var resting=false {didSet{if resting != oldValue {needsDisplay=true}}}
    var over=false {didSet{needsDisplay=true}}
    init(_ target:AnyObject,_ action:Selector){
        super.init(frame:Box(x:0,y:0,width:88,height:32))
        title="";isBordered=false;focusRingType = .none;self.target=target;self.action=action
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
        let shape=NSBezierPath(roundedRect:bounds.insetBy(dx:1,dy:1),xRadius:9.5,yRadius:9.5)
        NSColor.linen.withAlphaComponent(resting ? 0.05:isHighlighted ? 0.32:over ? 0.24:0.15).setFill();shape.fill()
        NSColor.linen.withAlphaComponent(window?.firstResponder===self ? 0.9:0.30).setStroke();shape.lineWidth=0.8;shape.stroke()
        ink(face == .quit ? Words.quitApp:face == .show ? Words.show:Words.quitting,bounds,font:.rounded(14,.semibold),color:NSColor.linen.withAlphaComponent(resting ? 0.6:1),align:.center)
    }
}

// Second thoughts: a line at the foot of the wall, for a while after an app has
// quit, that opens it again. Far from Quit, so no quick click lands on it.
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
        text=Words.again(name);setAccessibilityLabel(text)
        if extent(text,type).width>210 {text=Words.againShort}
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
