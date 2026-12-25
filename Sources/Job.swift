import AppKit
import SwiftUI

class Job: ObservableObject {
  var videoID = "", linkOverride = "", fixedSpec: String?, callback: (() -> Void)?,
    files = [String]()
  @Published var tracks = [Track]()
  @Published var vid = ""
  @Published var aid = ""
  @Published var title = ""
  @Published var parsing = false
  var probe: Process?, pending: DispatchWorkItem?
  var videos: [Track] { tracks.filter { $0.video && (!$0.combined || mode == 0) } }
  var singleAudio: [Track] { tracks.filter { !$0.video } }
  var extraction: Bool { mode == 1 && singleAudio.isEmpty && tracks.contains { $0.combined } }
  var audio: [Track] { extraction ? tracks.filter { $0.combined } : singleAudio }
  var combined: Bool { mode == 0 && videos.contains { $0.id == vid && $0.combined } }
  var selection: String? {
    let v =
      videos.first { $0.id == vid }?.id ?? videos.first(where: { !$0.combined })?.id
      ?? videos.first?.id
    let a = audio.first { $0.id == aid }?.id ?? audio.first?.id
    if mode == 1 { return a }
    guard let v = v else { return nil }
    if mode == 2 || combined { return v }
    guard let a = a else { return nil }
    return v + (mode == 3 ? "," : "+") + a
  }
  var totalText: String {
    guard let selection = selection else { return "—" }
    let ids = selection.split(whereSeparator: { $0 == "+" || $0 == "," })
    let sizes = ids.compactMap { id in tracks.first { $0.id == id }?.size }
    guard !sizes.isEmpty else { return "大小未知" }
    let total = Volume(
      bytes: sizes.reduce(0) { $0 + $1.bytes }, estimated: sizes.contains { $0.estimated })
    return total.text + (sizes.count < ids.count ? " + 未知部分" : "")
  }
  func reset() {
    pending?.cancel()
    pending = nil
    if let p = probe, p.isRunning { p.terminate() }
    probe = nil
    parsing = false
    tracks = []
    vid = ""
    aid = ""
    title = ""
    failed = false
  }
  func schedule(_ immediate: Bool = false) {
    guard !busy else { return }
    reset()
    let s = url.trimmingCharacters(in: .whitespacesAndNewlines)
    guard valid(s) else {
      msg = s.isEmpty ? "粘贴链接后自动读取下载规格" : "请输入完整的 HTTP 或 HTTPS 视频链接"
      return
    }
    parsing = true
    msg = "正在读取清晰度和音轨…"
    let task = DispatchWorkItem { [weak self] in self?.inspect(s) }
    pending = task
    DispatchQueue.main.asyncAfter(deadline: .now() + (immediate ? 0 : 0.55), execute: task)
  }
  func inspect(_ s: String) {
    let p = Process()
    let pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: bin + "yt-dlp")
    p.environment = environment()
    p.arguments = [
      "--ignore-config", "--js-runtimes", "deno:" + bin + "deno", "--no-playlist", "--playlist-end",
      "1", "--skip-download", "--no-warnings", "--no-colors", "--socket-timeout", "15", "--retries",
      "1", "-J", "--", s,
    ]
    p.standardInput = FileHandle.nullDevice
    p.standardOutput = pipe
    p.standardError = pipe
    do { try p.run() } catch {
      parsing = false
      failed = true
      msg = error.localizedDescription
      return
    }
    probe = p
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let data = pipe.fileHandleForReading.readDataToEndOfFile()
      p.waitUntilExit()
      let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
      let list = (obj?["formats"] as? [[String: Any]] ?? []).reversed().compactMap {
        Track($0, duration: (obj?["duration"] as? NSNumber)?.doubleValue ?? 0)
      }
      let source = obj?["extractor_key"] as? String ?? ""
      let rawID = obj?["id"] as? String ?? s
      let videoID = source.lowercased() == "youtube" ? rawID : source + ":" + rawID
      let playlist = obj?["entries"] != nil
      let name = obj?["title"] as? String ?? ""
      let error = String(data: data, encoding: .utf8)?.split(separator: "\n").last(where: {
        $0.hasPrefix("ERROR")
      }).map(String.init)
      DispatchQueue.main.async { [weak self] in
        guard let self = self, self.probe === p else { return }
        self.probe = nil
        self.parsing = false
        guard p.terminationStatus == 0, !list.isEmpty, !playlist else {
          self.failed = true
          let detail = error?.lowercased() ?? ""
          if playlist {
            self.msg = "请粘贴单个视频的播放页链接，暂不支持合集"
          } else if detail.contains("login") || detail.contains("logged-in")
            || detail.contains("sign in")
          {
            self.msg = "该页面需要登录或验证，当前仅支持公开可访问的内容"
          } else if detail.contains("unsupported url") {
            self.msg = "暂不支持此页面，请尝试单个视频播放页或媒体直链"
          } else {
            self.msg = error ?? "没有可用规格，请检查链接或重新解析"
          }
          return
        }
        self.videoID = videoID
        self.tracks = list
        self.title = name
        self.choose()
        if !list.contains(where: { $0.video }) { self.mode = 1 }
        self.msg =
          (source.isEmpty ? "" : source + " · ")
          + "已读取 \(list.filter{$0.video}.count) 个视频规格和 \(self.singleAudio.count) 条独立音轨"
      }
    }
  }
  func choose() {
    if !videos.contains(where: { $0.id == vid }) || (audio.isEmpty && mode == 0) {
      vid =
        (mode == 0 && audio.isEmpty
        ? videos.first(where: { $0.combined }) : videos.first(where: { !$0.combined }))?.id
        ?? videos.first?.id ?? ""
    }
    if !audio.contains(where: { $0.id == aid }) { aid = audio.first?.id ?? "" }
  }
  @Published var url = "" { didSet { if url != oldValue { schedule() } } }
  @Published var mode = 0 { didSet { choose() } }
  @Published var dir = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
  @Published var busy = false
  @Published var msg = "粘贴链接后自动读取下载规格"
  @Published var failed = false
  var proc: Process?, timer: Timer?, log: URL?, handle: FileHandle?, cancelled = false
  func stop() {
    guard let p = proc, p.isRunning else { return }
    cancelled = true
    let id = p.processIdentifier
    if getpgid(id) == id { kill(-id, SIGINT) } else { p.interrupt() }
    msg = "正在取消…"
  }
  @Published var meter = Meter()
  var reader: FileHandle?, buffer = Data(), lastError = ""
  func poll() {
    guard let p = proc, let log = log else { return }
    defer { callback?() }
    let done = !p.isRunning
    if let data = reader?.readDataToEndOfFile() { buffer.append(data) }
    if done { buffer.append(10) }
    var next = meter
    while let end = buffer.firstIndex(of: 10) {
      let line = String(decoding: buffer[..<end], as: UTF8.self).trimmingCharacters(
        in: .whitespacesAndNewlines)
      buffer.removeSubrange(...end)
      if line.hasPrefix("FILE ") { files.append(String(line.dropFirst(5))) }
      if line.hasPrefix("ERROR") { lastError = line }
      next.update(line)
    }
    if Date().timeIntervalSince(next.last) > 4 && !next.complete && next.speed != nil {
      next.speed = 0
      next.eta = nil
    }
    meter = next
    if done {
      timer?.invalidate()
      try? handle?.close()
      try? reader?.close()
      reader = nil
      try? FileManager.default.removeItem(at: log)
      busy = false
      proc = nil
      if p.terminationStatus == 0 { cancelled = false }
      if cancelled {
        msg = "已取消，重新下载可续传"
        return
      }
      failed = p.terminationStatus != 0
      msg =
        failed
        ? (lastError.isEmpty ? "下载失败，请检查网络与链接" : lastError)
        : "已完成 · "
          + (meter.complete ? Volume(bytes: meter.bytes, estimated: false).text + " · " : "")
          + "点击「打开文件夹」查看"
    }
  }
  func start() {
    guard !busy, !parsing, let spec = fixedSpec ?? selection else { return }
    let link =
      linkOverride.isEmpty ? url.trimmingCharacters(in: .whitespacesAndNewlines) : linkOverride
    failed = true
    guard valid(link) else {
      msg = "请输入完整的 HTTP 或 HTTPS 视频链接"
      return
    }
    let p = Process()
    let l = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    do {
      try Data().write(to: l)
      let f = try FileHandle(forWritingTo: l)
      p.executableURL = URL(fileURLWithPath: bin + "yt-dlp")
      p.arguments =
        args(mode, dir.path, spec)
        + (extraction ? ["--extract-audio", "--audio-format", "best"] : []) + ["--", link]
      var env = ProcessInfo.processInfo.environment
      env["PATH"] = bin + ":/usr/bin:/bin:/usr/sbin:/sbin"
      p.environment = env
      p.standardOutput = f
      p.standardError = f
      p.standardInput = FileHandle.nullDevice
      reader = try FileHandle(forReadingFrom: l)
      buffer = Data()
      lastError = ""
      var initial = Meter()
      initial.ids = spec.split(whereSeparator: { $0 == "+" || $0 == "," }).map(String.init)
      for t in tracks where initial.ids.contains(t.id) { initial.totals[t.id] = t.size?.bytes }
      initial.received = meter.received
      initial.finished = meter.finished
      meter = initial
      try p.run()
      handle = f
      log = l
      proc = p
      busy = true
      failed = false
      cancelled = false
      msg = "正在解析视频…"
      timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
        self?.poll()
      }
    } catch {
      try? reader?.close()
      msg = error.localizedDescription
      try? FileManager.default.removeItem(at: l)
    }
  }
}
