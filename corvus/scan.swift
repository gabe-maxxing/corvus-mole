import Foundation
import CryptoKit
import Darwin

struct Candidate: Codable {
    let path: String
    let kind: String
    let bytes: Int
    let modifiedDaysAgo: Int?
    let accessedDaysAgo: Int?
}

struct Report: Encodable {
    let roots: [String]
    let candidates: [Candidate]
    let duplicateGroups: [[String]]
    let skipped: Int
}

struct Entry {
    let candidate: Candidate
    let identity: String
}

func days(_ date: Date?) -> Int? {
    date.map { max(0, Int(Date().timeIntervalSince($0) / 86_400)) }
}

func identity(_ url: URL) -> String? {
    var info = stat()
    guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
    return "\(info.st_dev):\(info.st_ino)"
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.contains("--help") {
    print("Usage: corvus/scan [--root DIRECTORY ...] [--min-mib 100] [--age 180] [--duplicates] [--json]")
    exit(0)
}

var roots: [URL] = []
var limit = 100
var age = 180
var duplicates = false
var json = false
var index = 0
while index < arguments.count {
    let option = arguments[index]
    index += 1
    switch option {
    case "--duplicates": duplicates = true
    case "--json": json = true
    case "--root", "--min-mib", "--age":
        guard index < arguments.count else { fputs("Missing option value.\n", stderr); exit(64) }
        let value = arguments[index]
        index += 1
        if option == "--root" { roots.append(URL(fileURLWithPath: NSString(string: value).expandingTildeInPath)) }
        else {
            guard let number = Int(value), (1...1_000_000).contains(number) else { fputs("Invalid positive integer.\n", stderr); exit(64) }
            if option == "--age" { age = number } else { limit = number }
        }
    default: fputs("Unknown option. See --help.\n", stderr); exit(64)
    }
}

let fm = FileManager.default
if roots.isEmpty {
    roots = ["Downloads", "Desktop", "Documents", "Movies"].map { fm.homeDirectoryForCurrentUser.appendingPathComponent($0) }
        + [URL(fileURLWithPath: "/Applications")]
}
let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .isPackageKey,
                                 .isUbiquitousItemKey, .fileSizeKey, .contentAccessDateKey, .contentModificationDateKey]
let minimum = limit * 1_048_576
var entries: [Entry] = []
var apps: [Candidate] = []
var visited = Set<String>()
var skipped = 0
var scanned: [String] = []
for root in roots {
    let canonical = root.standardizedFileURL.resolvingSymlinksInPath()
    guard (try? canonical.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { skipped += 1; continue }
    let walker = fm.enumerator(at: canonical, includingPropertiesForKeys: Array(keys),
                               options: [.skipsHiddenFiles], errorHandler: { _, _ in skipped += 1; return true })
    guard let walker else { skipped += 1; continue }
    scanned.append(canonical.path)
    for case let file as URL in walker {
        guard let attrs = try? file.resourceValues(forKeys: keys) else { skipped += 1; continue }
        if attrs.isSymbolicLink == true || attrs.isUbiquitousItem == true || file.pathExtension == "icloud" {
            walker.skipDescendants()
            skipped += 1
            continue
        }
        let modified = days(attrs.contentModificationDate)
        let accessed = days(attrs.contentAccessDate)
        if attrs.isDirectory == true {
            if file.pathExtension.lowercased() == "app", visited.insert(file.path).inserted {
                apps.append(Candidate(path: file.path, kind: "app-review", bytes: 0,
                                      modifiedDaysAgo: modified, accessedDaysAgo: accessed))
            }
            if attrs.isPackage == true || file.pathExtension.lowercased() == "app" { walker.skipDescendants() }
            continue
        }
        guard attrs.isRegularFile == true, let size = attrs.fileSize,
              size >= minimum || (modified ?? 0) >= age,
              let fileIdentity = identity(file), visited.insert(fileIdentity).inserted else { continue }
        let row = Candidate(path: file.path, kind: size >= minimum ? "large-file" : "older-file", bytes: size,
                            modifiedDaysAgo: modified, accessedDaysAgo: accessed)
        entries.append(Entry(candidate: row, identity: fileIdentity))
    }
}

func digest(_ entry: Entry) -> String? {
    let url = URL(fileURLWithPath: entry.candidate.path)
    let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
    guard fd >= 0 else { return nil }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    var before = stat()
    guard fstat(fd, &before) == 0, before.st_mode & S_IFMT == S_IFREG,
          "\(before.st_dev):\(before.st_ino)" == entry.identity, before.st_size == entry.candidate.bytes else { return nil }
    var hasher = SHA256()
    var total = 0
    do {
        while let chunk = try handle.read(upToCount: 1_048_576), !chunk.isEmpty {
            total += chunk.count
            guard total <= entry.candidate.bytes else { return nil }
            hasher.update(data: chunk)
        }
    } catch { return nil }
    var after = stat()
    guard fstat(fd, &after) == 0, total == entry.candidate.bytes,
          before.st_mtimespec.tv_sec == after.st_mtimespec.tv_sec,
          before.st_mtimespec.tv_nsec == after.st_mtimespec.tv_nsec,
          before.st_ctimespec.tv_sec == after.st_ctimespec.tv_sec,
          before.st_ctimespec.tv_nsec == after.st_ctimespec.tv_nsec,
          identity(url) == entry.identity else { return nil }
    return hasher.finalize().map { String(format: "%02x", $0) }.joined()
}

var groups: [[String]] = []
if duplicates {
    for bucket in Dictionary(grouping: entries.filter { $0.candidate.bytes >= minimum }, by: { $0.candidate.bytes }).values where bucket.count > 1 {
        var hashes: [String: [String]] = [:]
        for entry in bucket {
            if let hash = digest(entry) { hashes[hash, default: []].append(entry.candidate.path) }
        }
        groups += hashes.values.filter { $0.count > 1 }.map { $0.sorted() }
    }
}
let candidates = (entries.map(\.candidate) + apps).sorted {
    $0.bytes == $1.bytes ? $0.path < $1.path : $0.bytes > $1.bytes
}
let report = Report(roots: scanned, candidates: candidates, duplicateGroups: groups.sorted { $0[0] < $1[0] }, skipped: skipped)
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
if json { print(String(decoding: try encoder.encode(report), as: UTF8.self)) }
else {
    print("Silt · Corvus Court disk scout")
    print("\(candidates.count) candidates across \(scanned.count) roots · \(skipped) skipped entries")
    for candidate in candidates.prefix(40) {
        let path = String(decoding: try encoder.encode(candidate.path), as: UTF8.self)
        print("\(ByteCountFormatter.string(fromByteCount: Int64(candidate.bytes), countStyle: .file))  \(candidate.kind)  \(path)")
    }
    for group in report.duplicateGroups { print("SHA-256 match: " + String(decoding: try encoder.encode(group), as: UTF8.self)) }
}
if scanned.isEmpty { exit(2) }
