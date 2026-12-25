import AppKit
import CryptoKit
import SwiftUI

let fm = FileManager.default
let built = Bundle.main.resourceURL!.appendingPathComponent("Tools")
let depot = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
  .appendingPathComponent("Shiliu/Components")
let shipped = ["2026.12.12", "v2.9.10", "v9.0.2-motrix.8"]
let repos = ["yt-dlp/yt-dlp", "denoland/deno", "motrixapp/ffmpeg-static"]
let toolNames = [["yt-dlp"], ["deno"], ["ffmpeg", "ffprobe"]]
struct StateFile: Codable {
  var folder: String, tags: [String]
}
func current() -> (URL, [String]) {
  if let data = try? Data(contentsOf: depot.appendingPathComponent("current.json")),
    let state = try? JSONDecoder().decode(StateFile.self, from: data),
    UUID(uuidString: state.folder) != nil, state.tags.count == 3
  {
    let url = depot.appendingPathComponent(state.folder)
    if toolNames.flatMap({ $0 }).allSatisfy({
      fm.isExecutableFile(atPath: url.appendingPathComponent($0).path)
    }) {
      return (url, state.tags)
    }
  }
  return (built, shipped)
}
var bin: String { current().0.path + "/" }
struct UpdateError: LocalizedError {
  let errorDescription: String?
  init(_ message: String) { errorDescription = message }
}
struct Release: Decodable {
  struct Asset: Decodable { let name: String, digest: String? }
  let tag_name: String, assets: [Asset]
}
struct Pack {
  let index: Int, tag: String, name: String, hash: String
}
func runTool(_ exe: String, _ args: [String], out: URL? = nil) throws {
  let p = Process()
  p.executableURL = URL(fileURLWithPath: exe)
  p.arguments = args
  p.environment = [
    "PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": fm.homeDirectoryForCurrentUser.path,
    "TMPDIR": fm.temporaryDirectory.path,
  ]
  p.standardError = FileHandle.nullDevice
  p.standardInput = FileHandle.nullDevice
  var target: FileHandle?
  if let out = out {
    try Data().write(to: out)
    target = try FileHandle(forWritingTo: out)
  }
  defer { try? target?.close() }
  p.standardOutput = target ?? FileHandle.nullDevice
  try p.run()
  p.waitUntilExit()
  guard p.terminationStatus == 0 else {
    throw UpdateError(
      exe.hasSuffix("/curl")
        ? "无法从 GitHub 完整下载，请稍后重试" : "组件验证失败 · " + URL(fileURLWithPath: exe).lastPathComponent)
  }
}
func fetch(_ url: String, _ dest: URL) throws {
  try runTool(
    "/usr/bin/curl",
    [
      "-q", "-fsSL", "--proto", "=https", "--proto-redir", "=https", "--connect-timeout", "12",
      "--max-time", "150", "--retry", "2", "--retry-all-errors", "-A", "HUAN/2.1.1", "-o",
      dest.path, url,
    ])
}
func pack(_ i: Int, _ data: Data) throws -> Pack {
  let rel = try JSONDecoder().decode(Release.self, from: data)
  let tag = rel.tag_name
  guard tag.range(of: "^[a-zA-Z0-9._-]+$", options: .regularExpression) != nil else {
    throw UpdateError("版本标签无效")
  }
  let name = [
    "yt-dlp_macos", "deno-aarch64-apple-darwin.zip",
    "ffmpeg-" + String(tag.dropFirst()) + "-darwin-arm64.zip",
  ][i]
  guard let hash = rel.assets.first(where: { $0.name == name })?.digest, hash.hasPrefix("sha256:"),
    hash.count == 71
  else { throw UpdateError("找不到可校验的发布包") }
  return Pack(index: i, tag: tag, name: name, hash: hash)
}
func checkUpdates() throws -> [Pack] {
  let url = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? fm.removeItem(at: url) }
  var changes = [Pack]()
  var errors = [String]()
  let versions = current().1
  for i in repos.indices {
    do {
      try fetch("https://api.github.com/repos/" + repos[i] + "/releases/latest", url)
      let item = try pack(i, Data(contentsOf: url))
      if item.tag.compare(versions[i], options: .numeric) == .orderedDescending {
        changes.append(item)
      }
    } catch { errors.append(toolNames[i][0] + " · " + error.localizedDescription) }
  }
  if !errors.isEmpty { throw UpdateError(errors.joined(separator: "\n")) }
  return changes
}
func extract(_ item: Pack, _ src: URL, _ dest: URL) throws {
  let hash = SHA256.hash(data: try Data(contentsOf: src, options: .mappedIfSafe)).map {
    String(format: "%02x", $0)
  }.joined()
  guard "sha256:" + hash == item.hash else { throw UpdateError("校验失败 · " + item.name) }
  for name in toolNames[item.index] {
    let target = dest.appendingPathComponent(name)
    if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
    if item.index == 0 {
      try fm.copyItem(at: src, to: target)
    } else {
      try runTool("/usr/bin/unzip", ["-p", src.path, name], out: target)
    }
    try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: target.path)
    try runTool("/usr/bin/codesign", ["--verify", "--strict", target.path])
    try runTool(target.path, [name.hasPrefix("ff") ? "-version" : "--version"])
  }
}
func upgrade(_ changes: [Pack]) throws {
  let folder = UUID().uuidString
  let dest = depot.appendingPathComponent(folder)
  let base = current()
  var tags = base.1
  try fm.createDirectory(
    at: depot, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
  do {
    try fm.copyItem(at: base.0, to: dest)
    try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dest.path)
    for item in changes {
      let src = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? fm.removeItem(at: src) }
      try fetch(
        "https://github.com/" + repos[item.index] + "/releases/download/" + item.tag + "/"
          + item.name, src)
      try extract(item, src, dest)
      tags[item.index] = item.tag
    }
    let state = StateFile(folder: folder, tags: tags)
    try JSONEncoder().encode(state).write(
      to: depot.appendingPathComponent("current.json"), options: .atomic)
  } catch {
    try? fm.removeItem(at: dest)
    throw error
  }
}
class Updater: ObservableObject {
  @Published var status = ""
  static let shared = Updater()
  func prompt(_ title: String, _ body: String, _ action: String = "好", cancel: Bool = false) -> Bool
  {
    let a = NSAlert()
    a.messageText = title
    a.informativeText = body
    a.addButton(withTitle: action)
    if cancel { a.addButton(withTitle: "取消") }
    return a.runModal() == .alertFirstButtonReturn
  }
  func check() {
    guard status.isEmpty else { return }
    status = "检查中…"
    DispatchQueue.global(qos: .utility).async {
      do {
        let changes = try checkUpdates()
        DispatchQueue.main.async {
          self.status = ""
          let versions = current().1
          let lines = repos.indices.map { i in
            toolNames[i].joined(separator: " / ") + "   " + versions[i]
              + (changes.first(where: { $0.index == i }).map { " → " + $0.tag } ?? "")
          }.joined(separator: "\n")
          if changes.isEmpty {
            _ = self.prompt("下载组件均为最新版本", lines)
            return
          }
          guard self.prompt("发现组件更新", lines + "\n\n更新完成后新任务会使用新版。", "下载并安装", cancel: true) else {
            return
          }
          self.status = "更新中…"
          DispatchQueue.global(qos: .utility).async {
            do {
              try upgrade(changes)
              DispatchQueue.main.async {
                self.status = ""
                _ = self.prompt("组件已更新", "已校验并启用新版本。")
              }
            } catch { self.report(error) }
          }
        }
      } catch { self.report(error) }
    }
  }
  func report(_ error: Error) {
    DispatchQueue.main.async {
      self.status = ""
      _ = self.prompt("未更改当前组件", error.localizedDescription)
    }
  }
}
