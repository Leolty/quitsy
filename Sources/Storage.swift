import Foundation
import Darwin

struct DiskEntry: Encodable {
    let id: Int
    let name: String
    let folder: Bool
    var bytes: Int64
}
struct DiskSummary: Encodable {
    let label: String
    let total: Int64
    let free: Int64
    let skipped: Int
    let counted: Int
    let entries: [DiskEntry]
    let canGoBack: Bool
    let volume: Int64
}

/// Traverse only the user's selected subtree. Open directory descriptors relative
/// to their parent without following a final symlink. File contents are never read.
final class FolderWalk {
    private var links = Set<ino_t>()
    private var skipped = 0, counted = 0
    private var root: dev_t = 0
    private var top = [DiskEntry]()
    private var lastProgress = Date()
    private let stopped: () -> Bool
    private let progress: (Int) -> Void

    init(stopped: @escaping () -> Bool = {false}, progress: @escaping (Int) -> Void = {_ in}) {
        self.stopped = stopped
        self.progress = progress
    }

    func measure(_ url: URL, canGoBack: Bool = false) -> DiskSummary? {
        var info = stat()
        let fd = open(url.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { return nil }
        guard fstat(fd,&info) == 0, info.st_flags & UInt32(SF_DATALESS) == 0 else { close(fd); return nil }
        root = info.st_dev
        var volume = statfs()
        let valid = fstatfs(fd, &volume) == 0
        let free = valid ? Int64(volume.f_bavail) * Int64(volume.f_bsize) : 0
        let size = valid ? Int64(volume.f_blocks) * Int64(volume.f_bsize) : 0
        let bytes = walk(fd, depth:0)
        guard !stopped() else { return nil }
        top.sort { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return DiskSummary(label:url.lastPathComponent, total:bytes, free:free, skipped:skipped, counted:counted,
                           entries:Array(top.prefix(120)), canGoBack:canGoBack, volume:size)
    }

    private func walk(_ descriptor: Int32, depth:Int) -> Int64 {
        guard depth < 96, let dir = fdopendir(descriptor) else { close(descriptor); skipped += 1; return 0 }
        defer { closedir(dir) }
        var sum: Int64 = 0
        while !stopped() {
            errno = 0
            guard let entry = readdir(dir) else { if errno != 0 { skipped += 1 }; break }
            let name = withUnsafeBytes(of: entry.pointee.d_name) { raw in
                String(validatingUTF8:raw.baseAddress!.assumingMemoryBound(to:CChar.self))
            }
            guard let name, name != ".", name != ".." else { continue }
            var info = stat()
            guard fstatat(descriptor, name, &info, AT_SYMLINK_NOFOLLOW) == 0, info.st_dev == root,
                  info.st_flags & UInt32(SF_DATALESS) == 0 else { skipped += 1; continue }
            let kind = info.st_mode & S_IFMT
            let folder = kind == S_IFDIR
            guard folder || kind == S_IFREG else { skipped += 1; continue }
            counted += 1
            if counted % 500 == 0 && Date().timeIntervalSince(lastProgress) > 0.25 {
                progress(counted)
                lastProgress = Date()
            }
            let bytes: Int64
            if folder {
                let sub = openat(descriptor, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                guard sub >= 0 else { skipped += 1; continue }
                bytes = walk(sub,depth:depth+1)
            } else {
                if info.st_nlink > 1 && !links.insert(info.st_ino).inserted { continue }
                bytes = Int64(info.st_blocks) * 512
            }
            sum += bytes
            if depth==0 { top.append(DiskEntry(id:top.count+1, name:name, folder:folder, bytes:bytes)) }
        }
        return sum
    }
}
