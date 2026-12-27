import Foundation
@main
enum DiskTest {
 static func main() throws {
    let fm = FileManager.default
    let base = URL(fileURLWithPath:"work/test-"+UUID().uuidString)
    let big = base.appendingPathComponent("A/big")
    let small = base.appendingPathComponent("B")
    try fm.createDirectory(at:big,withIntermediateDirectories:true)
    try fm.createDirectory(at:small,withIntermediateDirectories:true)
    let data=Data((0..<108000).map{_ in UInt8.random(in: 0...255)})
    let file=big.appendingPathComponent("movie")
    try data.write(to:file)
    try Data([3,1,4]).write(to:small.appendingPathComponent("note"))
    try fm.linkItem(at:file,to:big.appendingPathComponent("duplicate"))
    try fm.createSymbolicLink(at:base.appendingPathComponent("loop"),withDestinationURL:base)
    let result = FolderWalk().measure(base)!
    assert(result.entries.map{$0.name} == ["A","B"])
    assert(result.entries[0].bytes >= 108000 && result.entries[0].bytes < 216000)
    assert(result.skipped==1 && result.free>0 && result.volume>=result.free)
    assert(FolderWalk().measure(base.appendingPathComponent("loop"))==nil)
    assert(FolderWalk(stopped:{true}).measure(base)==nil)
    print("Storage checks passed. Allocation, hard links, symlinks, sorting and cancellation.")
    try fm.removeItem(at:base)
 }
}
