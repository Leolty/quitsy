import Foundation

// What can be changed, and what it is when nobody has changed it.
enum Prefs {
    enum Age:Int,CaseIterable {case grows,baby,grown,old}
    static let changed=Notification.Name("PipsqueaksPrefs")
    private static let store=UserDefaults.standard
    private static func read<T>(_ key:String,_ other:T)->T {store.object(forKey:key) as? T ?? other}
    private static func write(_ key:String,_ value:Any?){
        store.set(value,forKey:key)
        apply();NotificationCenter.default.post(name:changed,object:nil)
    }
    // A coat, or none for a surprise after every restart.
    static var coat:Int? {
        get{let c=read("Coat",-1);return (0..<Markings.coats).contains(c) ? c:nil}
        set{write("Coat",newValue ?? -1)}
    }
    static var age:Age {
        get{Age(rawValue:read("Age",0)) ?? .grows}
        set{write("Age",newValue.rawValue)}
    }
    // The question it opens with, or none for the last one asked.
    static var opens:Order? {
        get{Order(rawValue:read("Opens",Order.open.rawValue))}
        set{write("Opens",newValue?.rawValue ?? -1)}
    }
    static var lastAsked:Order {
        get{Order(rawValue:read("LastAsked",Order.open.rawValue)) ?? .open}
        set{store.set(newValue.rawValue,forKey:"LastAsked")}
    }
    static var motion:Int {
        get{max(0,min(2,read("Motion",1)))}
        set{write("Motion",newValue)}
    }
    static var light:Hour? {
        get{Hour(rawValue:read("Light",-1))}
        set{write("Light",newValue?.rawValue ?? -1)}
    }
    // Days without use before silk gathers. 0 is never.
    static var dust:Double {
        get{read("DustAfter",14.0)}
        set{write("DustAfter",newValue)}
    }
    static var shortcut:Bool {
        get{read("Shortcut",false)}
        set{write("Shortcut",newValue)}
    }
    // Apps that stay open on purpose and needn't hang on the wall.
    static var leftOut:[String:String] {
        get{read("LeftOut",[:])}
        set{write("LeftOut",newValue)}
    }
    static var hour:Hour {light ?? .now}
    static func apply(){Cord.give=[0.0,1.0,2.4][motion]}
    static func reset(){
        for k in ["Coat","Age","Opens","LastAsked","Motion","Light","DustAfter","Shortcut","LeftOut"] {store.removeObject(forKey:k)}
        apply();NotificationCenter.default.post(name:changed,object:nil)
    }
}
