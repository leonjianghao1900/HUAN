import AppKit

let application = NSApplication.shared
let delegate = Delegate()
application.setActivationPolicy(.regular)
application.delegate = delegate
application.run()
