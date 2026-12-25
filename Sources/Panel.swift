import AppKit
import SwiftUI

let accent = Color(red: 0.46, green: 0.32, blue: 0.78)
struct Panel: View {
  @ObservedObject var updater = Updater.shared
  @ObservedObject var j: Job
  @ObservedObject var queue: QueueStore
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(
          width: 46, height: 46)
        VStack(alignment: .leading) {
          Text("HUAN").font(.title.bold())
          Text("在线视频下载工具").foregroundStyle(.secondary)
        }
        Spacer()
        Picker("", selection: $queue.page) {
          Text("新建下载").tag(0)
          Text("任务列表 · \(queue.rows.filter{!$0.phase.history}.count)").tag(1)
          Text("下载历史").tag(2)
        }.pickerStyle(.segmented).labelsHidden().frame(width: 330)
        Spacer()
        Button(updater.status.isEmpty ? "组件更新" : updater.status) { updater.check() }.disabled(
          !updater.status.isEmpty)
        Button("打开文件夹") { NSWorkspace.shared.open(j.dir) }
      }
      if !queue.warning.isEmpty { Text(queue.warning).foregroundStyle(.red) }
      if queue.page == 0 {
        VStack(alignment: .leading, spacing: 10) {
          HStack {
            TextField("粘贴视频网页链接或媒体直链", text: $j.url).textFieldStyle(.plain).onSubmit {
              j.schedule(true)
            }
            Button("粘贴") { j.url = NSPasteboard.general.string(forType: .string) ?? "" }
          }
          .padding(12).background(
            Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
          LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12
          ) {
            ForEach(0..<4) { i in card(i) }
          }
          VStack(alignment: .leading, spacing: 9) {
            HStack {
              Text(j.title.isEmpty ? "下载规格" : j.title).font(.headline).lineLimit(1).help(j.title)
              Spacer()
              if j.parsing { ProgressView().controlSize(.small) }
              Button(j.parsing ? "取消解析" : "重新解析") {
                if j.parsing {
                  j.reset()
                  j.msg = "解析已取消"
                } else {
                  j.schedule(true)
                }
              }.disabled(j.url.isEmpty)
            }
            row("视频清晰度", j.videos, $j.vid, j.mode == 1, "仅音频模式")
            row(
              j.extraction ? "提取来源" : "音频质量", j.audio, $j.aid, j.mode == 2 || j.combined,
              j.combined ? "使用视频自带音轨" : "仅画面模式")
            Divider()
            HStack {
              Label("预计下载总大小", systemImage: "arrow.down.circle").font(.callout)
              Spacer()
              Text(j.totalText).font(.headline.monospacedDigit()).foregroundStyle(
                Color(nsColor: .labelColor))
            }.padding(.top, 2).help("按选中轨道相加，约表示估算值。合并后的文件大小可能略有变化。")
          }.padding(14).background(
            Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
          HStack {
            Image(systemName: "folder")
            Text(j.dir.path).lineLimit(1).truncationMode(.middle)
            Spacer()
            Button("更改…") {
              let p = NSOpenPanel()
              p.canChooseDirectories = true
              p.canChooseFiles = false
              p.canCreateDirectories = true
              p.directoryURL = j.dir
              if p.runModal() == .OK, let u = p.url { j.dir = u }
            }
          }.padding(.vertical, 6)
        }.disabled(j.busy)
        Divider()
        HStack {
          Text(
            !j.tracks.isEmpty && j.selection == nil
              ? "此模式缺少独立轨道，请切换模式" : (j.extraction ? "将下载所选原文件并提取音频，显示的是下载量" : j.msg)
          ).font(.callout).foregroundStyle(j.failed ? Color.red : Color.secondary).lineLimit(3)
            .help(j.msg).textSelection(.enabled)
          Spacer()
          Button("加入下载队列") {
            if queue.add(j) {
              j.url = ""
              queue.page = 1
            }
          }.disabled(j.parsing || j.selection == nil).buttonStyle(.borderedProminent).controlSize(
            .large
          ).tint(accent)
        }.frame(height: 54)
      } else {
        taskList(queue.page == 2)
      }
    }.padding(24).frame(width: 720, height: 660, alignment: .top).background(
      Color(nsColor: .windowBackgroundColor))
  }
  func taskList(_ history: Bool) -> some View {
    let items = queue.rows.filter { $0.phase.history == history }.sorted {
      history ? ($0.ended ?? $0.created) > ($1.ended ?? $1.created) : $0.created < $1.created
    }
    return VStack(spacing: 12) {
      HStack {
        Text(history ? "本机记录 · 共 \(items.count) 条" : "同时下载上限 3 · 其余按添加顺序排队").foregroundStyle(
          .secondary)
        Spacer()
        Button("＋ 新建下载") { queue.page = 0 }
      }
      if items.isEmpty {
        Spacer()
        Image(systemName: history ? "clock.arrow.circlepath" : "tray").font(.largeTitle)
          .foregroundStyle(.secondary)
        Text(history ? "暂无下载历史" : "暂无下载任务").font(.headline)
        Spacer()
      } else {
        ScrollView {
          LazyVStack(spacing: 10) { ForEach(items) { e in taskCard(e) } }
        }
      }
    }
  }
  func taskCard(_ e: Entry) -> some View {
    let m = e.meter
    return VStack(alignment: .leading, spacing: 9) {
      HStack {
        Image(systemName: types[e.mode].2).foregroundStyle(accent)
        Text(e.title).font(.headline).lineLimit(1).help(e.title)
        Spacer()
        Text(e.phase == .running ? m.stage : e.phase.rawValue).foregroundStyle(
          e.phase == .error ? Color.red : Color.secondary)
      }
      Text(types[e.mode].0 + " · " + e.details).font(.caption).foregroundStyle(.secondary)
        .lineLimit(2).help(e.details)
      if !e.phase.history {
        HStack {
          metric(
            "实时速度",
            e.phase == .running
              ? (m.speed.map { Volume(bytes: $0, estimated: false).text + "/s" } ?? "—") : "—")
          metric("已下载", Volume(bytes: m.bytes, estimated: false).text)
          metric("下载进度", m.percent.map { String(format: "%.1f%%", $0) } ?? "—")
          metric("预计剩余", e.phase == .running ? m.remaining : "—")
        }
        ProgressView(value: m.percent ?? (e.phase == .running ? nil : 0), total: 100)
          .progressViewStyle(.linear).tint(accent)
      } else if !e.message.isEmpty {
        Text(e.message).font(.caption).foregroundStyle(.red).lineLimit(3).help(e.message)
          .textSelection(.enabled)
      }
      HStack {
        Text((e.ended ?? e.created).formatted(date: .abbreviated, time: .shortened)).font(.caption)
          .foregroundStyle(.secondary)
        if e.phase.history && m.bytes > 0 {
          Text(Volume(bytes: m.bytes, estimated: false).text).font(.caption)
        }
        Spacer()
        Button("打开目录") {
          let urls = e.files.filter { FileManager.default.fileExists(atPath: $0) }.map {
            URL(fileURLWithPath: $0)
          }
          if urls.isEmpty {
            NSWorkspace.shared.open(e.dir)
          } else {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
          }
        }.help(e.dir.path)
        switch e.phase {
        case .running, .waiting: Button("暂停") { queue.pause(e.id) }.disabled(m.complete)
        case .stopping: EmptyView()
        case .paused:
          Button("取消任务") { queue.cancel(e.id) }.help("保留已下载的部分文件")
          Button("继续") { queue.resume(e.id) }.buttonStyle(.borderedProminent).tint(accent)
        case .error, .cancelled, .done:
          Button("重新解析") {
            j.dir = e.dir
            j.mode = e.mode
            j.url = e.link
            j.schedule(true)
            queue.page = 0
          }
          if e.phase != .done {
            Button("重试") {
              queue.resume(e.id)
              queue.page = 1
            }
          }
          Button("移除记录") {
            queue.rows.removeAll { $0.id == e.id }
            queue.save()
          }.help("仅移除本地记录，保留文件")
        }
      }.controlSize(.small)
    }.padding(14).background(
      Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
  }
  func metric(_ title: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(title).font(.caption).foregroundStyle(.secondary)
      Text(value).font(.system(size: 14, weight: .semibold).monospacedDigit()).lineLimit(1)
        .minimumScaleFactor(0.78)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
  func row(
    _ heading: String, _ options: [Track], _ value: Binding<String>, _ off: Bool, _ hint: String
  ) -> some View {
    HStack {
      Text(heading).frame(width: 82, alignment: .leading)
      if off || options.isEmpty {
        Text(off ? hint : (j.parsing ? "解析中…" : (j.tracks.isEmpty ? "等待解析" : "无独立轨道")))
          .foregroundStyle(.secondary)
        Spacer()
      } else {
        Picker(heading, selection: value) {
          ForEach(options) { item in Text(item.label).tag(item.id) }
        }.labelsHidden().frame(maxWidth: .infinity)
      }
    }.frame(height: 26)
  }
  func card(_ i: Int) -> some View {
    let t = types[i]
    let on = j.mode == i
    return Button {
      j.mode = i
    } label: {
      HStack(spacing: 12) {
        Image(systemName: t.2).font(.title2).foregroundStyle(accent).frame(width: 26)
        VStack(alignment: .leading, spacing: 5) {
          Text(t.0).font(.headline)
          Text(t.1).font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        Image(systemName: on ? "checkmark.circle.fill" : "circle").foregroundStyle(
          on ? accent : Color.secondary.opacity(0.4))
      }
      .padding(15).frame(height: 74).background(
        on ? accent.opacity(0.09) : Color(nsColor: .controlBackgroundColor),
        in: RoundedRectangle(cornerRadius: 12)
      ).overlay(
        RoundedRectangle(cornerRadius: 12).stroke(
          on ? accent : Color.gray.opacity(0.22), lineWidth: on ? 1.6 : 1))
    }.buttonStyle(.plain)
  }
}
