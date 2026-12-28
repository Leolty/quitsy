import AppKit
import Carbon.HIToolbox

// The menus at the top of the screen, for when it has a window of its own.
@MainActor enum MainMenu {
    static func install(_ app:Pipsqueaks){
        let bar=NSMenu()
        func menu(_ title:String,_ fill:(NSMenu)->Void)->NSMenu{
            let m=NSMenu(title:title),item=NSMenuItem()
            item.submenu=m;bar.addItem(item);fill(m);return m
        }
        func add(_ m:NSMenu,_ title:String,_ action:Selector?,_ key:String="",_ target:AnyObject?=nil,_ mask:NSEvent.ModifierFlags = .command)->NSMenuItem{
            let i=m.addItem(withTitle:title,action:action,keyEquivalent:key)
            i.target=target;i.keyEquivalentModifierMask=mask;return i
        }
        _=menu(Words.title){m in
            _=add(m,"About "+Words.title,#selector(NSApplication.orderFrontStandardAboutPanel(_:)))
            m.addItem(.separator())
            _=add(m,Words.settings,#selector(Pipsqueaks.openSettings),",",app)
            m.addItem(.separator())
            _=add(m,"Hide "+Words.title,#selector(NSApplication.hide(_:)),"h")
            _=add(m,"Hide Others",#selector(NSApplication.hideOtherApplications(_:)),"h",nil,[.command,.option])
            _=add(m,"Show All",#selector(NSApplication.unhideAllApplications(_:)))
            m.addItem(.separator())
            _=add(m,Words.quit,#selector(NSApplication.terminate(_:)),"q")
        }
        _=menu("View"){m in
            for (n,o) in Order.asked.enumerated() {
                add(m,o.label,#selector(Pipsqueaks.askFromMenu(_:)),"\(n+1)",app).tag=n
            }
            m.addItem(.separator())
            _=add(m,Words.sample,#selector(Pipsqueaks.sampleMode),"",app)
        }
        NSApp.windowsMenu=menu("Window"){m in
            _=add(m,"Close",#selector(NSWindow.performClose(_:)),"w")
            _=add(m,"Minimize",#selector(NSWindow.performMiniaturize(_:)),"m")
        }
        NSApp.mainMenu=bar
    }
}

// ⌃⌥⌘O from anywhere. Registered with the system, so it needs no permission
// and sees no other key.
@MainActor final class Shortcut {
    static let name="⌃⌥⌘O"
    private var key:EventHotKeyRef?,handler:EventHandlerRef?
    private let run:()->Void
    init(_ run:@escaping ()->Void){self.run=run}
    var on=false {didSet{if on != oldValue {on ? start():stop()}}}
    private func start(){
        var kind=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(),{_,_,me in
            guard let me else{return noErr}
            let s=Unmanaged<Shortcut>.fromOpaque(me).takeUnretainedValue()
            MainActor.assumeIsolated{s.run()}
            return noErr
        },1,&kind,Unmanaged.passUnretained(self).toOpaque(),&handler)
        RegisterEventHotKey(UInt32(kVK_ANSI_O),UInt32(controlKey|optionKey|cmdKey),EventHotKeyID(signature:0x50495053,id:1),GetApplicationEventTarget(),0,&key)
    }
    private func stop(){
        if let key {UnregisterEventHotKey(key)};key=nil
        if let handler {RemoveEventHandler(handler)};handler=nil
    }
}
