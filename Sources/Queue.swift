import AppKit
import SwiftUI

enum Phase: String, Codable {
  case waiting = "排队中"
  case running = "下载中"
  case stopping = "正在暂停"
  case paused = "已暂停"
  case done = "已完成"
  case error = "失败"
  case cancelled = "已取消"
  var history: Bool { self == .done || self == .error || self == .cancelled }
}
struct Entry: Codable, Identifiable {
  var id = UUID(), created = Date(), ended: Date?
  var link: String, videoID: String, title: String, mode: Int, dir: URL, spec: String,
    tracks: [Track]
  var phase = Phase.waiting, meter = Meter(), message = "", files = [String]()
  var details: String { tracks.map { $0.label }.joined(separator: "  /  ") }
}
class QueueStore: ObservableObject {
  @Published var page = 0
  @Published var rows = [Entry]()
  @Published var warning = ""
  let file: URL
  var active = [UUID: Job]()
  var lastSave = Date()
  var blocked = false
  init(
    file: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Shiliu/tasks.json")
  ) {
    self.file = file
    if FileManager.default.fileExists(atPath: file.path) {
      do {
        var saved = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))
        for i in saved.indices where !saved[i].phase.history { saved[i].phase = .paused }
        rows = saved
      } catch {
        blocked = true
        warning = "无法读取历史记录，已保留原文件"
      }
    }
  }
  func save() {
    guard !blocked else { return }
    do {
      try FileManager.default.createDirectory(
        at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
        attributes: [.posixPermissions: 0o700])
      try JSONEncoder().encode(rows).write(to: file, options: .atomic)
      lastSave = Date()
      warning = ""
    } catch { warning = "无法保存任务记录，请检查磁盘空间和权限" }
  }
  func add(_ j: Job) -> Bool {
    guard let spec = j.selection, !j.parsing, !blocked else { return false }
    let ids = spec.split(whereSeparator: { $0 == "+" || $0 == "," }).map(String.init)
    let link = j.url.trimmingCharacters(in: .whitespacesAndNewlines)
    let entry = Entry(
      link: link, videoID: j.videoID, title: j.title.isEmpty ? link : j.title, mode: j.mode,
      dir: j.dir, spec: spec, tracks: j.tracks.filter { ids.contains($0.id) })
    if conflict(entry) {
      j.failed = true
      j.msg = "相同文件已在任务列表中，请继续原任务或更换目录"
      return false
    }
    rows.append(entry)
    save()
    pump()
    return true
  }
  func conflict(_ e: Entry) -> Bool {
    rows.contains { r in
      r.id != e.id && !r.phase.history && r.videoID == e.videoID
        && r.dir.standardizedFileURL == e.dir.standardizedFileURL && r.mode == e.mode
        && (r.spec == e.spec
          || (e.mode == 3 && r.tracks.contains { t in e.tracks.contains { $0.id == t.id } }))
    }
  }
  func pump() {
    while active.count < 3, let i = rows.firstIndex(where: { $0.phase == .waiting }) {
      let e = rows[i]
      let j = Job()
      j.linkOverride = e.link
      j.dir = e.dir
      j.mode = e.mode
      j.tracks = e.tracks
      j.fixedSpec = e.spec
      j.meter = e.meter
      j.callback = { [weak self, weak j] in
        guard let self = self, let j = j, let k = self.rows.firstIndex(where: { $0.id == e.id })
        else { return }
        self.rows[k].meter = j.meter
        if j.busy {
          if Date().timeIntervalSince(self.lastSave) > 3 { self.save() }
          return
        }
        self.active[e.id] = nil
        self.rows[k].phase = j.cancelled ? .paused : (j.failed ? .error : .done)
        self.rows[k].message = j.failed ? j.msg : ""
        self.rows[k].files = j.files
        self.rows[k].ended = j.cancelled ? nil : Date()
        self.save()
        self.pump()
      }
      active[e.id] = j
      rows[i].phase = .running
      j.start()
      if !j.busy {
        active[e.id] = nil
        rows[i].phase = .error
        rows[i].message = j.msg
        rows[i].ended = Date()
      }
    }
    save()
  }
  func pause(_ id: UUID) {
    guard let i = rows.firstIndex(where: { $0.id == id }) else { return }
    if let j = active[id] {
      guard !j.meter.complete, j.proc?.isRunning == true else { return }
      rows[i].phase = .stopping
      j.stop()
    } else if rows[i].phase == .waiting {
      rows[i].phase = .paused
    }
    save()
  }
  func resume(_ id: UUID) {
    guard let i = rows.firstIndex(where: { $0.id == id }), active[id] == nil else { return }
    if conflict(rows[i]) {
      warning = "相同文件已在任务列表中"
      return
    }
    rows[i].phase = .waiting
    rows[i].ended = nil
    rows[i].message = ""
    pump()
  }
  func cancel(_ id: UUID) {
    guard let i = rows.firstIndex(where: { $0.id == id }), active[id] == nil else { return }
    rows[i].phase = .cancelled
    rows[i].ended = Date()
    save()
  }
  func shutdown() {
    for (id, j) in active {
      j.callback = nil
      j.stop()
      if let i = rows.firstIndex(where: { $0.id == id }) {
        rows[i].meter = j.meter
        rows[i].phase = .paused
      }
      if let l = j.log { try? FileManager.default.removeItem(at: l) }
    }
    save()
  }
}
