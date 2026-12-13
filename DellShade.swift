import Cocoa

final class BlackView: NSView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() {
        let blank = NSCursor(image: NSImage(size: NSSize(width: 16, height: 16)), hotSpot: .zero)
        addCursorRect(bounds, cursor: blank)
    }
}

final class Cover: NSWindow {
    override var canBecomeKey: Bool { true }
    var restore: (() -> Void)?
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { restore?() }
    }
    override func mouseDown(with event: NSEvent) {
        restore?()
    }
}

final class Shade: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    var cover: Cover?

    static func titles(for names: [String]) -> [String] {
        names.enumerated().map { index, name in
            let suffix = names.filter { $0 == name }.count > 1 ? " (Display \(index + 1))" : ""
            return "Black Out \(name)\(suffix)"
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        item.button?.image = NSImage(systemSymbolName: "moon.fill", accessibilityDescription: "Dell Shade")
        item.button?.toolTip = "Dell Shade"
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if cover != nil {
            menu.addItem(withTitle: "Restore Display", action: #selector(restore), keyEquivalent: "").target = self
        } else {
            let screens = NSScreen.screens
            for (screen, title) in zip(screens, Self.titles(for: screens.map { $0.localizedName })) {
                let entry = menu.addItem(withTitle: title, action: #selector(blackOut(_:)), keyEquivalent: "")
                entry.target = self
                entry.representedObject = screen
            }
        }
        let hint = menu.addItem(withTitle: "Click black screen or press Esc", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Dell Shade", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
    }

    @objc func blackOut(_ sender: NSMenuItem) {
        guard cover == nil, let screen = sender.representedObject as? NSScreen,
              NSScreen.screens.contains(screen) else { return }
        let window = Cover(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.backgroundColor = .black
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.restore = { [weak self] in self?.restore() }
        cover = window
        NSApp.activate(ignoringOtherApps: true)
        window.contentView = BlackView(frame: NSRect(origin: .zero, size: screen.frame.size))
        window.makeKeyAndOrderFront(nil)
    }

    @objc func restore() {
        guard let window = cover else { return }
        cover = nil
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
