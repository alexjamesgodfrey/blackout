import Cocoa

final class Cover: NSWindow {
    override var canBecomeKey: Bool { true }
    var restore: (() -> Void)?
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { restore?() }
    }
    override func resignKey() {
        super.resignKey()
        restore?()
    }
}

final class Shade: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let action = NSMenuItem(title: "Black Out Dell", action: #selector(toggle), keyEquivalent: "")
    var cover: Cover?
    var dell: NSScreen? { NSScreen.screens.first { $0.localizedName.contains("U5226KW") } }

    func applicationDidFinishLaunching(_ notification: Notification) {
        item.button?.image = NSImage(systemSymbolName: "moon.fill", accessibilityDescription: "Dell Shade")
        item.button?.toolTip = "Dell Shade"
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        action.target = self
        menu.addItem(action)
        let hint = menu.addItem(withTitle: "Press Esc to restore", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Dell Shade", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
        item.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        action.isEnabled = dell != nil || cover != nil
        action.title = cover != nil ? "Restore Dell" : (dell == nil ? "Dell Disconnected" : "Black Out Dell")
    }

    @objc func toggle() {
        if cover != nil { restore(); return }
        guard let screen = dell else { return }
        let window = Cover(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.backgroundColor = .black
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.restore = { [weak self] in self?.restore() }
        cover = window
        NSApp.activate(ignoringOtherApps: true)
        NSCursor.hide()
        window.makeKeyAndOrderFront(nil)
    }

    func restore() {
        guard let window = cover else { return }
        cover = nil
        NSCursor.unhide()
        window.orderOut(nil)
        NSApp.hide(nil)
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { restore() }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let shade = Shade()
app.delegate = shade
app.run()
