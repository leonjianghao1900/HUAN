import AppKit
import SwiftUI

struct Meter: Codable {
  var ids = [String]()
  var totals = [String: Double](), received = [String: Double]()
  var finished = Set<String>()
  var speed: Double?, eta: Double?
  var last = Date()
  var stage = "正在连接…"
  var bytes: Double { received.values.reduce(0, +) }
  var total: Double? {
    !ids.isEmpty && totals.count == ids.count ? totals.values.reduce(0, +) : nil
  }
  var complete: Bool { !ids.isEmpty && finished.count == ids.count }
  var percent: Double? {
    if complete { return 100 }
    guard let n = total, n > 0 else { return nil }
    return min(99.9, bytes * 100 / n)
  }
  var remaining: String {
    if complete { return "00:00" }
    guard let t = eta, t.isFinite, t >= 0, t < 1e9 else { return "—" }
    let s = Int(ceil(t))
    return s >= 3600
      ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
      : String(format: "%02d:%02d", s / 60, s % 60)
  }
  mutating func update(_ line: String) {
    if line == "POST Merger started" {
      stage = "正在合并音视频…"
      return
    }
    let a = line.split(separator: " ")
    guard a.count == 8, a[0] == "PROG" else { return }
    let id = String(a[1])
    guard ids.contains(id) else { return }
    func value(_ i: Int) -> Double? {
      guard let v = Double(a[i]), v.isFinite, v >= 0 else { return nil }
      return v
    }
    last = Date()
    if let n = value(3) { received[id] = n }
    if let n = value(4) ?? value(5), n > 0 { totals[id] = n }
    speed = nil
    eta = nil
    if a[2] == "finished" {
      finished.insert(id)
      if let n = value(3) ?? totals[id] {
        received[id] = n
        totals[id] = n
      }
      stage = complete ? "正在保存…" : "正在切换轨道…"
      return
    }
    stage = ids.count > 1 ? (id == ids.first ? "下载画面" : "下载音频") : "下载中"
    if let rate = value(6), rate > 0 {
      speed = rate
      if let n = total { eta = max(0, n - bytes) / rate }
    }
    if eta == nil && finished.count + 1 == ids.count { eta = value(7) }
  }
}
