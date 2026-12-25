import AppKit
import SwiftUI

class Delegate: NSObject, NSApplicationDelegate {
  @objc func checkTools() { Updater.shared.check() }
  @objc func revertTools() {
    let u = Updater.shared
    guard u.status.isEmpty else { return }
    if current().0 == built {
      _ = u.prompt("正在使用内置组件", shipped.joined(separator: "  ·  "))
      return
    }
    if u.prompt("恢复内置组件？", "后续任务将使用安装包内的版本。", "恢复", cancel: true) {
      do { try fm.removeItem(at: depot.appendingPathComponent("current.json")) } catch {
        u.report(error)
      }
    }
  }

  let job = Job(), queue = QueueStore()
  var window: NSWindow!
  func applicationDidFinishLaunching(_ notification: Notification) {
    let menu = NSMenu()
    let item = menu.addItem(withTitle: "HUAN", action: nil, keyEquivalent: "")
    item.submenu = NSMenu()
    item.submenu?.addItem(withTitle: "检查组件更新…", action: #selector(checkTools), keyEquivalent: "u")
      .target = self
    item.submenu?.addItem(withTitle: "恢复内置组件…", action: #selector(revertTools), keyEquivalent: "")
      .target = self
    item.submenu?.addItem(.separator())
    item.submenu?.addItem(
      withTitle: "退出HUAN", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    let edit = menu.addItem(withTitle: "编辑", action: nil, keyEquivalent: "")
    edit.submenu = NSMenu()
    for (title, key, action) in [
      ("剪切", "x", "cut:"), ("复制", "c", "copy:"), ("粘贴", "v", "paste:"), ("全选", "a", "selectAll:"),
    ] { edit.submenu?.addItem(withTitle: title, action: Selector(action), keyEquivalent: key) }
    NSApp.mainMenu = menu
    window = NSWindow(
      contentViewController: NSHostingController(rootView: Panel(j: job, queue: queue)))
    window.styleMask = [.titled, .closable, .miniaturizable]
    window.title = "HUAN"
    window.center()
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
  func applicationWillTerminate(_ n: Notification) {
    job.reset()
    queue.shutdown()
  }
}
