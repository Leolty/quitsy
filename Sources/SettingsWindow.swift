import SwiftUI
import ServiceManagement

@MainActor final class SettingsWindow:NSObject,NSWindowDelegate {
    private var window:NSWindow?
    // Whoever is living here right now, for the picture.
    static var resident:(()->(growth:Growth,coat:Int))?
    func open(){
        if window==nil {
            let w=NSWindow(contentRect:Box(x:0,y:0,width:460,height:min(814,(NSScreen.main?.visibleFrame.height ?? 900)-24)),styleMask:[.titled,.closable,.fullSizeContentView],backing:.buffered,defer:false)
            w.title="Settings";w.titleVisibility = .hidden;w.titlebarAppearsTransparent=true
            w.isReleasedWhenClosed=false;w.delegate=self
            let view=NSHostingView(rootView:SettingsPage(now:Shown()));view.sizingOptions=[]
            w.contentView=view;w.center();window=w
        }
        NSApp.activate(ignoringOtherApps:true)
        window?.makeKeyAndOrderFront(nil)
    }
    var isOpen:Bool {window != nil}
    func windowWillClose(_ n:Notification){window?.contentView=nil;window=nil}
}

// What the page shows. Written without @State, which needs a compiler plug-in
// that only comes with Xcode.
@MainActor private final class Shown:ObservableObject {
    @Published var picture:NSImage?
    @Published var tick=0
    @Published var login=SMAppService.mainApp.status == .enabled
    @Published var problem:String?
}

private struct SettingsPage:View {
    @ObservedObject var now:Shown
    private static var loginOn:Bool {SMAppService.mainApp.status == .enabled}
    // Prefs is where things are kept. This only reads it again when it changes.
    private func pref<T>(_ get:@escaping ()->T,_ set:@escaping (T)->Void)->Binding<T> {
        Binding(get:{_=now.tick;return get()},set:{set($0)})
    }
    private var lives:(growth:Growth,coat:Int) {_=now.tick;return SettingsWindow.resident?() ?? (Growth(2),Markings.pip)}
    private func other(_ step:Int){Prefs.coat=(lives.coat+step+Markings.coats)%Markings.coats}

    var body:some View {
        VStack(spacing:0){
            portrait
            Form{
                Section("The spider"){
                    Toggle("Somebody new after every restart",isOn:pref({Prefs.coat==nil},{Prefs.coat=$0 ? nil:lives.coat}))
                    Picker("Age",selection:pref({Prefs.age},{Prefs.age=$0})){
                        Text("As old as the last restart").tag(Prefs.Age.grows)
                        Divider()
                        Text("Always a baby").tag(Prefs.Age.baby)
                        Text("Always grown up").tag(Prefs.Age.grown)
                        Text("Always old").tag(Prefs.Age.old)
                    }
                }
                Section("The wall"){
                    Picker("Opens on",selection:pref({Prefs.opens?.rawValue ?? -1},{Prefs.opens=Order(rawValue:$0)})){
                        ForEach(Order.asked,id:\.rawValue){Text($0.label).tag($0.rawValue)}
                        Divider()
                        Text("Whatever I looked at last").tag(-1)
                    }
                    Picker("Movement",selection:pref({Prefs.motion},{Prefs.motion=$0})){
                        Text("Still").tag(0);Text("Gentle").tag(1);Text("Lively").tag(2)
                    }.pickerStyle(.segmented)
                    Picker("Light",selection:pref({Prefs.light?.rawValue ?? -1},{Prefs.light=Hour(rawValue:$0)})){
                        Text("Follows the day").tag(-1)
                        Divider()
                        Text("Day").tag(0);Text("Sunset").tag(1);Text("Night").tag(2)
                    }
                    Picker("Silk gathers on apps unused for",selection:pref({Prefs.dust},{Prefs.dust=$0})){
                        Text("1 week").tag(7.0);Text("2 weeks").tag(14.0);Text("1 month").tag(30.0)
                        Divider()
                        Text("Never").tag(0.0)
                    }
                }
                Section{
                    if out.isEmpty {
                        Text("Right-click an app on the wall to leave it out, if it’s always open on purpose.").foregroundStyle(.secondary)
                    }
                    ForEach(out,id:\.key){a in
                        HStack{
                            if let i=icon(a.key) {Image(nsImage:i).resizable().frame(width:20,height:20)}
                            Text(a.name);Spacer()
                            Button("Hang Up Again"){Prefs.leftOut[a.key]=nil}
                        }
                    }
                }header:{Text("Left out")}
                Section{
                    Toggle("Start at login",isOn:Binding(get:{now.login},set:{start($0)}))
                    Toggle("Open from anywhere with \(Shortcut.name)",isOn:pref({Prefs.shortcut},{Prefs.shortcut=$0}))
                }footer:{
                    HStack{
                        Text("Pipsqueaks \(Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "")").foregroundStyle(.tertiary)
                        Spacer()
                        Button("Reset"){Prefs.reset()}.buttonStyle(.link)
                    }.padding(.top,4)
                }
            }.formStyle(.grouped)
        }
        .frame(width:460).frame(maxHeight:.infinity)
        .ignoresSafeArea()
        .onAppear{draw()}
        .onReceive(NotificationCenter.default.publisher(for:Prefs.changed)){_ in now.tick+=1;draw()}
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)){_ in now.login=Self.loginOn}
        .alert(now.problem ?? "",isPresented:Binding(get:{now.problem != nil},set:{if !$0 {now.problem=nil}})){Button("OK"){}}
    }
    private var portrait:some View {
        ZStack(alignment:.bottom){
            Color(nsColor:NSColor(hex:0x5a4534))
            if let picture=now.picture {Image(nsImage:picture).resizable().aspectRatio(contentMode:.fill)}
            HStack(spacing:14){
                arrow("chevron.left","Previous coat"){other(-1)}
                Text(Markings.names[lives.coat]).font(.system(size:17,weight:.semibold,design:.rounded)).foregroundStyle(Color(nsColor:.linen)).frame(width:72)
                arrow("chevron.right","Next coat"){other(1)}
            }
            .shadow(color:.black.opacity(0.4),radius:3,y:1).padding(.bottom,10)
        }
        .frame(width:460,height:216).clipped()
    }
    private func arrow(_ name:String,_ says:String,_ run:@escaping ()->Void)->some View {
        Button(action:run){Image(systemName:name).font(.system(size:13,weight:.bold)).foregroundStyle(Color(nsColor:.linen)).frame(width:30,height:26).contentShape(Rectangle())}
            .buttonStyle(.plain).accessibilityLabel(says)
    }
    private var out:[(key:String,name:String)] {_=now.tick;return Prefs.leftOut.map{($0.key,$0.value)}.sorted{$0.name.localizedStandardCompare($1.name) == .orderedAscending}}
    private func icon(_ key:String)->NSImage? {NSWorkspace.shared.urlForApplication(withBundleIdentifier:key).map{NSWorkspace.shared.icon(forFile:$0.path)}}
    private func start(_ on:Bool){
        let s=SMAppService.mainApp
        do {on ? try s.register():try s.unregister()}
        catch {now.problem=Words.loginFailed}
        if on && s.status == .requiresApproval {now.problem=Words.loginPrompt}
        now.login=Self.loginOn
    }
    // The same spider in the same light, drawn once.
    private func draw(){
        let l=lives
        autoreleasepool{
            guard let s=Stage(hour:Prefs.hour,growth:l.growth,coat:l.coat) else{return}
            s.mark([]);s.advance(0.4)
            guard let i=s.still(scale:3)?.cropping(to:CGRect(x:405*3,y:308*3,width:355*3,height:167*3)) else{return}
            now.picture=NSImage(cgImage:i,size:NSSize(width:460,height:216))
        }
    }
}
