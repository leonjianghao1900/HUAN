import AppKit
import SwiftUI

struct Volume: Codable {
  let bytes: Double
  let estimated: Bool
  var text: String {
    let unit =
      bytes >= 1e9
      ? (1e9, "GB") : bytes >= 1e6 ? (1e6, "MB") : bytes >= 1e3 ? (1e3, "KB") : (1.0, "B")
    let n = bytes / unit.0
    return (estimated ? "约 " : "") + String(format: n < 10 ? "%.2f" : "%.1f", n) + " " + unit.1
  }
  static func read(_ f: [String: Any], duration: Double, video: Bool, combined: Bool) -> Volume? {
    func number(_ k: String) -> Double? {
      guard let v = (f[k] as? NSNumber)?.doubleValue, v.isFinite, v > 0 else { return nil }
      return v
    }
    if let b = number("filesize") { return Volume(bytes: b, estimated: false) }
    if let b = number("filesize_approx") { return Volume(bytes: b, estimated: true) }
    let seconds = number("duration") ?? duration
    guard seconds > 0 else { return nil }
    var rate = number("tbr")
    if rate == nil {
      if combined {
        if let v = number("vbr"), let a = number("abr") { rate = v + a }
      } else {
        rate = number(video ? "vbr" : "abr")
      }
    }
    guard let r = rate else { return nil }
    return Volume(bytes: r * 125 * seconds, estimated: true)
  }
}
struct Track: Identifiable, Codable {
  let size: Volume?

  let id: String, label: String, video: Bool, combined: Bool
  init?(_ f: [String: Any], duration: Double = 0) {
    guard let key = f["format_id"] as? String,
      key.range(of: "^[a-zA-Z0-9_.-]+$", options: .regularExpression) != nil,
      f["has_drm"] as? Bool != true
    else { return nil }
    func str(_ k: String) -> String { f[k] as? String ?? "" }
    func num(_ k: String) -> Int { (f[k] as? NSNumber)?.intValue ?? 0 }
    let v = str("vcodec")
    let a = str("acodec")
    let ext = str("ext").lowercased()
    guard !["mhtml", "jpg", "png", "webp", "gif", "vtt", "srt"].contains(ext),
      str("format_note").lowercased() != "storyboard"
    else { return nil }
    let audioExt = ["m4a", "mp3", "aac", "opus", "flac", "ogg", "wav", "weba", "mka"].contains(ext)
    video =
      v != "none"
      && (!v.isEmpty
        || (!audioExt
          && (num("height") > 0
            || ["mp4", "webm", "mov", "mkv", "flv", "ts", "m4v", "m3u8", "avi", "3gp"].contains(ext))))
    let sound = a != "none" && (!a.isEmpty || audioExt || video || v == "none")
    guard video || sound else { return nil }
    id = key
    combined = video && sound
    size = Volume.read(f, duration: duration, video: video, combined: combined)
    var parts = [size?.text ?? "大小未知"]
    if video {
      if num("height") > 0 { parts.append("\(num("width"))×\(num("height"))") }
      if num("fps") > 0 { parts.append("\(num("fps")) fps") }
      if str("dynamic_range").hasPrefix("HDR") { parts.append(str("dynamic_range")) }
    } else {
      if !str("language").isEmpty { parts.append(str("language")) }
      let rate = max(num("abr"), num("tbr"))
      if rate > 0 { parts.append("约 \(rate) kbps") }
      if num("asr") > 0 { parts.append("\(Double(num("asr"))/1000) kHz") }
      if num("audio_channels") > 0 { parts.append("\(num("audio_channels")) 声道") }
    }
    let codec = (video ? v : a).components(separatedBy: ".")[0].uppercased()
    parts += [str("ext").uppercased() + " " + (codec == "MP4A" ? "AAC" : codec), "#" + key]
    if combined { parts.append(a.isEmpty ? "原始文件" : "含音频") }
    label = parts.joined(separator: " · ")
  }
}
func environment() -> [String: String] {
  var env = ProcessInfo.processInfo.environment
  env["PATH"] = bin + ":/usr/bin:/bin:/usr/sbin:/sbin"
  return env
}
let types = [
  ("完整视频", "画面和声音合成一个文件", "play.rectangle.fill"), ("仅音频", "保留原始音轨", "waveform"),
  ("仅画面", "无声视频", "film"), ("音视频分开", "分别保存画面和音轨", "rectangle.split.2x1"),
]
func args(_ mode: Int, _ dir: String, _ spec: String) -> [String] {
  let a = [
    "--ignore-config", "--js-runtimes", "deno:" + bin + "deno", "--no-playlist", "--playlist-end",
    "1", "--continue", "--no-overwrites", "--newline", "--no-colors", "--progress",
    "--progress-template",
    "download:PROG %(info.format_id)s %(progress.status)s %(progress.downloaded_bytes)s %(progress.total_bytes)s %(progress.total_bytes_estimate)s %(progress.speed)s %(progress.eta)s",
    "--progress-template", "postprocess:POST %(progress.postprocessor)s %(progress.status)s",
    "--print", "after_move:FILE %(filepath)s", "--no-simulate", "--ffmpeg-location", bin,
    "--socket-timeout", "20", "-P", dir, "-f", spec, "-o",
    "%(title).135B [%(id)s] - " + types[mode].0 + " %(format_id)s" + ".%(ext)s",
  ]
  return a
}
func valid(_ s: String) -> Bool {
  guard let u = URLComponents(string: s), ["https", "http"].contains(u.scheme?.lowercased() ?? ""),
    let h = u.host?.lowercased(), u.user == nil, u.password == nil, u.port == nil
  else { return false }
  return h.contains(".") && !h.hasSuffix(".local") && (u.path.count > 1 || u.query != nil)
    && !s.contains(where: { $0.isWhitespace })
}
