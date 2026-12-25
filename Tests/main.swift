import Foundation

let job = Job()
func track(_ id: String, _ video: Bool, _ audio: Bool, _ fields: [String: Any]) -> Track {
  Track(
    fields.merging([
      "format_id": id, "vcodec": video ? "avc" : "none", "acodec": audio ? "aac" : "none",
    ]) { a, _ in a }, duration: 100)!
}
job.tracks = [
  track("1", true, false, ["filesize": 10_000_000, "filesize_approx": 3]),
  track("2", false, true, ["abr": 160]), track("3", true, true, ["filesize": 14_000_000]),
  track("4", false, true, [:]), track("5", true, false, ["filesize_approx": 5_000_000]),
]
for (i, t) in ["约 12.0 MB", "约 2.00 MB", "10.0 MB", "约 12.0 MB"].enumerated() {
  job.mode = i
  print(job.totalText)
  precondition(job.totalText == t)
}
job.mode = 0
job.vid = "3"
precondition(job.totalText == "14.0 MB")
job.vid = "5"
precondition(job.totalText == "约 7.00 MB")
job.aid = "4"
precondition(job.totalText == "约 5.00 MB + 未知部分")
job.mode = 1
precondition(job.totalText == "大小未知")
job.reset()
precondition(job.totalText == "—")
precondition(valid("https://www.bilibili.com/video/BV1234/"))
precondition(!valid("file:///example.mp4"))
let raw = Track(["format_id": "mp4", "ext": "mp4"])!
job.tracks = [raw]
job.mode = 0
precondition(job.selection == "mp4")
job.mode = 1
precondition(job.extraction && job.selection == "mp4")
var meter = Meter()
meter.ids = ["v", "a"]
meter.totals = ["v": 800, "a": 200]
meter.update("PROG v finished 800 800 NA NA NA")
meter.update("PROG a downloading 100 200 NA 50 NA")
precondition(meter.percent == 90 && meter.remaining == "00:02")
print("HUAN tests passed")
