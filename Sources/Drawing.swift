import AppKit

typealias Box = NSRect
typealias Point = NSPoint
extension NSColor {
    convenience init(hex:Int, alpha:CGFloat=1) {
        self.init(srgbRed:CGFloat((hex>>16)&255)/255,green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:alpha)
    }
}

extension NSFont {
    static func rounded(_ size:CGFloat, _ weight:NSFont.Weight = .medium, numbers:Bool=false) -> NSFont {
        let base=NSFont.systemFont(ofSize:size,weight:weight)
        if numbers, let rounded=base.fontDescriptor.withDesign(.rounded) {
            let descriptor=rounded.addingAttributes([.featureSettings:[[NSFontDescriptor.FeatureKey.typeIdentifier:kNumberSpacingType, .selectorIdentifier:kMonospacedNumbersSelector]]])
            return NSFont(descriptor:descriptor,size:size) ?? base
        }
        return base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor:$0,size:size) } ?? base
    }
}

func ease(_ v:Double)->Double {
    let u=max(0,min(1,v))
    return u*u*(3-2*u)
}

enum Drawing {
    static func picture(_ image:NSImage,in box:Box){
        image.draw(in:box,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:[.interpolation:NSImageInterpolation.high.rawValue])
    }
}

func extent(_ text:String,_ font:NSFont)->NSSize {(text as NSString).size(withAttributes:[.font:font])}

func ink(_ text:String,_ rect:Box,font:NSFont,color:NSColor = .white,align:NSTextAlignment = .left){
    let style=NSMutableParagraphStyle()
    style.lineBreakMode = .byTruncatingTail
    style.alignment=align
    let attrs:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:color,.paragraphStyle:style]
    let h=(text as NSString).size(withAttributes:attrs).height
    (text as NSString).draw(in:Box(x:rect.minX,y:round(2*(rect.midY-h/2))/2,width:rect.width,height:ceil(h)+1),withAttributes:attrs)
}

func stroke(_ points:[Point],_ color:NSColor,_ width:CGFloat=1) {
    let path=NSBezierPath()
    path.move(to:points[0])
    for p in points.dropFirst() {path.line(to:p)}
    color.setStroke();path.lineWidth=width;path.lineCapStyle = .round;path.lineJoinStyle = .round;path.stroke()
}
func ellipse(_ r:Box,_ fill:NSColor) {
    fill.setFill();NSBezierPath(ovalIn:r).fill()
}
