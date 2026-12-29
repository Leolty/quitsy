import AppKit

// Hidden panel. All dispatches below are spies, no applications are controlled.
@main enum IntentTests {
    @MainActor static func main() async {
        _ = NSApplication.shared
        var failures = 0
        func check(_ condition: Bool, _ name: String) {
            print(condition ? "ok" : "FAILED", name)
            if !condition { failures += 1 }
        }
        func delay(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds*1e9)) }
        let app = Quitsy()
        app.testRun = true
        let sample = Example.picture()
        var sent = [Int]()
        func present(_ sample: Snapshot) -> Home {
            app.show(sample:sample)
            let h = app.home!
            h.quit = { sent.append($0.id); return true }
            return h
        }
        func click(_ h: Home) {
            // The physical spot formerly occupied by Quit. Include the actual view hit test.
            let p = h.convert(Point(x:245,y:497),to:h.superview)
            if let button = h.hitTest(p) as? NSButton { button.performClick(nil) }
        }
        let h = present(sample)
        let a = h.rows[0].id, b = h.rows[1].id
        check(h.subject?.id == a && h.selected == nil && !h.canPress, "leader is informational")
        h.select(b); h.sort(.last)
        check(h.selected == nil && !h.canPress, "sort clears permission")
        h.sort(.open); h.select(a); click(h)
        check(sent == [a] && h.selected == nil, "explicit click sends once and consumes choice")
        app.sampleData.removeAll { $0.id == a }
        app.update()
        await delay(5.6)
        click(h)
        check(sent == [a], "isolated late click cannot quit B")
        check(h.subject?.id == a && h.reading.2 == Words.hasQuit("Messages"), "what has quit keeps its words, nobody moves up")
        h.select(b)
        check(h.subject?.id == b && h.canPress, "choosing takes the words over")
        sent = []
        app.sampleRequests=Requests()
        let h2 = present(sample)
        h2.select(a); click(h2)
        app.hide()
        let h3 = present(sample)
        check(h3.requests.pending[a] != nil && !h3.canPress, "waiting survives panel dismissal")
        app.hide()
        let less = Snapshot(days:sample.days,apps:sample.apps.filter{$0.id != a},reduce:true)
        let h4 = present(less)
        await delay(1.1)
        click(h4)
        check(sent == [a], "isolated click after exit while closed cannot quit B")
        check(h4.requests.recent.first?.id == a, "recovery survives dismissal")
        sent = []
        app.sampleRequests=Requests()
        let h5 = present(sample)
        h5.select(a)
        let stale = h5.subviews.first { $0 is QuitButton } as! QuitButton
        app.sampleData.removeAll { $0.id == a }
        app.update()
        await delay(0.8)
        stale.performClick(nil)
        check(sent.isEmpty, "external exit invalidates stale action")
        sent = []
        app.sampleRequests=Requests()
        let h6 = present(sample)
        h6.select(a); h6.press(); h6.select(b)
        app.sampleData.removeAll { $0.id == a }; app.update()
        check(h6.subject?.id == b && h6.selected == b && h6.canPress, "A finishing preserves B")
        h6.press()
        check(sent == [a,b], "explicit choice works on first press")
        app.sampleData.removeAll{$0.id==b};app.update()
        check(h6.requests.recent.map(\.id)==[b,a],"both confirmed exits are individually recoverable")
        app.sampleRequests=Requests()
        sent=[]
        let h7=present(sample)
        let lead=h7.rows[0]
        let menu=h7.context(for:a)
        let saved=h7.subviews.first{$0 is QuitButton}!
        h7.select(b)
        menu.performActionForItem(at:menu.numberOfItems-1)
        _=saved.accessibilityPerformPress()
        check(sent.isEmpty,"stale menu and VoiceOver action cannot reach B")
        func key(_ repeatKey:Bool) {
            let event=NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:0,windowNumber:0,context:nil,characters:"\r",charactersIgnoringModifiers:"\r",isARepeat:repeatKey,keyCode:36)!
            app.home!.keyDown(with:event)
        }
        key(true)
        check(sent.isEmpty,"holding Return cannot quit a newly selected app")
        let staleMenu=h7.context(for:a)
        h7.toggleProtection(lead)
        h7.press();key(false);click(h7)
        staleMenu.performActionForItem(at:staleMenu.numberOfItems-1)
        check(sent.isEmpty && !app.requestQuit(lead) && h7.rows[0].id==a && !h7.canPress,"lock at all entry points and unchanged rank")
        let h8=present(sample)
        h8.select(a);h8.press()
        check(h8.requests.locked(lead) && !h8.canPress && sent.isEmpty,"locked on reopening")
        h8.toggleProtection(lead)
        check(sent.isEmpty && h8.canPress,"unlock alone is harmless")
        key(false);key(false)
        check(sent==[a],"key dispatch consumes permission")
        let h9=present(sample)
        h9.select(b);h9.press()
        check(h9.requests.pending.count==2,"concurrent independent requests")
        app.sampleData.removeAll{$0.id==b};app.update()
        app.sampleData.removeAll{$0.id==a};app.update()
        check(h9.requests.recent.map(\.id)==[a,b],"reverse completion order")
        let h10=present(sample)
        h10.quit={_ in false}
        h10.select(a);h10.press()
        check(!h10.canPress && h10.requests.pending.isEmpty && h10.requests.recent.isEmpty,"rejected request consumes choice without claiming success")
        let pref=UserDefaults(suiteName:"com.leolty.Quitsy.IntentTests")!
        let savedBook=Requests(defaults:pref)
        if !savedBook.locked(lead) {savedBook.toggle(lead)}
        let restored=Requests(defaults:pref)
        check(restored.locked(lead),"protection survives a new instance")
        restored.toggle(lead)
        app.hide()
        if failures > 0 {exit(1)}
        print("PASS")
    }
}
