import Foundation
import AppKit
import CryptoKit
import Darwin

let fs = FileManager.default
let args = CommandLine.arguments
let appID = "net.superjoker.macos"
enum UpdateError: Error { case rejected }
func require(_ condition: Bool) throws {
    if !condition { throw UpdateError.rejected }
}
func tool(_ path: String, _ arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    try process.run()
    process.waitUntilExit()
    try require(process.terminationStatus == 0)
}
func validate(_ url: URL, version: String? = nil) throws {
    try require(url.pathExtension == "app" && url.resolvingSymlinksInPath().path == url.path)
    guard let bundle = Bundle(url: url), bundle.bundleIdentifier == appID else { throw UpdateError.rejected }
    if let expected = version {
        try require(bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == expected)
    }
    try tool("/usr/bin/codesign", ["--verify","--deep","--strict",url.path])
}
func stageDir(_ path: String, app: URL) throws -> URL {
    let url = URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL
    try require(url.lastPathComponent.range(of: "^\\.superjoker-[0-9a-f]{24}$", options: .regularExpression) != nil)
    try require(url.deletingLastPathComponent().path == app.deletingLastPathComponent().path)
    try require(url.resolvingSymlinksInPath().path == url.path)
    return url
}
func swap(_ first: URL, _ second: URL) throws {
    try require(renamex_np(first.path,second.path,UInt32(RENAME_SWAP)) == 0)
}
func install(_ app: URL) throws {
    let dir = try stageDir(args[3], app: app)
    try require(app.path == args[2])
    guard let pid = Int32(args[1]), let parent = NSRunningApplication(processIdentifier: pid),
          parent.bundleURL?.path == app.path else { throw UpdateError.rejected }
    let archive = dir.appendingPathComponent("new.dmg")
    let digest = SHA256.hash(data: try Data(contentsOf: archive, options: .mappedIfSafe))
    try require(digest.map { String(format: "%02x", $0) }.joined() == args[4])
    let mount = dir.appendingPathComponent("volume")
    let incoming = dir.appendingPathComponent("previous.app")
    try fs.createDirectory(at: mount, withIntermediateDirectories: false)
    try tool("/usr/bin/hdiutil", ["attach","-readonly","-nobrowse","-mountpoint",mount.path,archive.path])
    do {
        let source = mount.appendingPathComponent("超级小丑.app")
        try validate(source, version: args[5])
        try tool("/usr/bin/ditto", [source.path, incoming.path])
    } catch {
        try? tool("/usr/bin/hdiutil", ["detach",mount.path])
        throw error
    }
    try tool("/usr/bin/hdiutil", ["detach",mount.path])
    try fs.removeItem(at: mount)
    try validate(incoming, version: args[5])
    try validate(app)
    try fs.removeItem(at: archive)
    try args[5].write(to: dir.appendingPathComponent("ready"), atomically: true, encoding: .utf8)
    for _ in 0..<300 {
        if kill(pid,0) != 0 && errno == ESRCH { break }
        usleep(100000)
    }
    try require(kill(pid,0) != 0 && errno == ESRCH)
    do {
        try swap(app,incoming)
        do {
            try validate(app, version: args[5])
            let canonical = app.deletingLastPathComponent().appendingPathComponent("超级小丑.app")
            let rename = !fs.fileExists(atPath: canonical.path)
            if rename { try fs.moveItem(at: app, to: canonical) }
            do { try tool("/usr/bin/open", [(rename ? canonical : app).path]) }
            catch {
                if rename { try fs.moveItem(at: canonical, to: app) }
                throw error
            }
        } catch { try swap(app,incoming); throw error }
    } catch {
        let alert = NSAlert()
        alert.messageText = "Super Joker · 更新失败 / Update failed"
        alert.informativeText = "Please download manually. Backup location: " + dir.path
        alert.runModal()
        throw error
    }
}
do {
    let app = URL(fileURLWithPath: args[0]).resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    if args.count == 4 && args[1] == "cleanup" {
        let dir = try stageDir(args[2], app: app)
        let marker = dir.appendingPathComponent("ready")
        let backup = dir.appendingPathComponent("previous.app")
        try validate(app, version: args[3])
        try require(try String(contentsOf: marker, encoding: .utf8) == args[3])
        try validate(backup)
        try fs.removeItem(at: backup)
        try fs.removeItem(at: marker)
        try fs.removeItem(at: dir)
    } else {
        try require(args.count == 6)
        try install(app)
    }
} catch {
    print("Update unavailable:",error)
    exit(1)
}
