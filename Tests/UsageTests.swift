import Foundation
import Darwin
@main
enum Tests {
    static func main() {
        let sampler = UsageSampler()
        let roots: [Int: pid_t] = [1:10, 2:20, 3:30]
        let tree: [pid_t:[pid_t]] = [10:[11,20,11],11:[12,10],20:[21],21:[20]]
        var inputs: [pid_t:ProcessSample] = [:]
        func run(_ t: UInt64) -> [AppUse] {
            sampler.collect(roots, now:t, read:{ inputs[$0] }, children:{tree[$0] ?? []}).readings
        }
        for i:pid_t in [10,11,12,20,21] { inputs[i] = ProcessSample(birth:1, footprint:5,ticks:10) }
        let a=run(100)
        assert(a[0].ram==15 && a[1].ram==10 && a[2].ram==nil)
        assert(a.allSatisfy{$0.cpu==nil})
        inputs[11]=ProcessSample(birth:1,footprint:5,ticks:160)
        inputs[21]=ProcessSample(birth:5,footprint:6,ticks:3000)
        let b=run(200)
        assert(b[0].cpu==150 && b[1].cpu==0 && b[1].incomplete)
        assert(b[2].incomplete && b[2].cpu==nil)
        sampler.reset()
        let pid=getpid()
        let p=Process()
        p.executableURL=URL(fileURLWithPath:"/bin/sleep")
        p.arguments=["3"]
        try! p.run()
        defer { if p.isRunning { p.terminate() } }
        let live=sampler.collect([1:pid]).readings[0]
        let childCount=ProcessSample.children(pid).count
        print("Real process group:",live.processes,"processes,",childCount,"children")
        assert(live.processes==2 && (live.ram ?? 0)>0 && live.cpu==nil)
        let start=Date()
        while Date().timeIntervalSince(start)<0.28 { _ = mach_absolute_time() }
        let cpu=sampler.collect([1:pid]).readings[0].cpu!
        print("Single busy thread measured",cpu,"%")
        assert(cpu > 3 && cpu < 135)
        print("Memory and CPU checks passed.")
    }
}
