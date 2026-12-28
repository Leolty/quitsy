import Foundation

// The light on the wall follows the day.
enum Hour:Int,CaseIterable {
    case window,sun,lamp
    static var now:Self {of(Date())}
    static func of(_ date:Date)->Self {
        switch Calendar.current.component(.hour,from:date){
        case 7..<16:return .window
        case 16..<19:return .sun
        default:return .lamp
        }
    }
}
