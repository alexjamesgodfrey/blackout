import AppKit

@main
final class BlackoutApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let identifiers = Identifiers()
    private var windows: [DisplayID: Cover] = [:]
    private var timer: Timer?
    private var previousApp: NSRunningApplication?
    private var awakeActivity: NSObjectProtocol?
    private(set) var keepAwake = false
    private(set) var session = Session()
    let preferences: Preferences
    lazy var restoreShortcut = Shortcut(.restore) { [weak self] in self?.restoreAll() }
    lazy var pointerShortcut = Shortcut(.pointer) { [weak self] in self?.toggleAtPointer() }

    init(preferences: Preferences = Preferences(defaults: .standard)) {
        self.preferences = preferences
        super.init()
    }

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = BlackoutApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        if preferences.pointerShortcut { pointerShortcut.start() }
        let center = NSWorkspace.shared.notificationCenter
        for event in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification,
                      NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                      NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(self, selector: #selector(workspaceChanged(_:)), name: event, object: nil)
        }
        refresh()
        updateStatus()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { refresh() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        restoreAll()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        pointerShortcut.stop()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        resetSession()
    }

    @objc private func workspaceChanged(_ notification: Notification) { resetSession() }

    private func resetSession() {
        previousApp = nil
        keepAwake = false
        restoreAll()
    }

    func refresh() {
        // HDR headroom changes can send the same notification as an unplug.
        if session.refresh(.current()) {
            identifiers.dismiss()
            render()
        }
    }

    func choose(_ choice: Choice, from snapshot: Layout) {
        refresh()
        guard session.layout == snapshot else { return }
        identifiers.dismiss()
        session.apply(choice, from: snapshot, minutes: preferences.minutes, now: Date())
        render()
    }

    func restoreAll() {
        identifiers.dismiss()
        session.clear()
        render()
    }

    func identify() {
        refresh()
        identifiers.show(session.layout)
    }

    func togglePointerShortcut() {
        preferences.pointerShortcut.toggle()
        if preferences.pointerShortcut { pointerShortcut.start() }
        else { pointerShortcut.stop() }
    }

    private func toggleAtPointer() {
        guard NSApp.modalWindow == nil else { return }
        refresh()
        if let choice = session.pointerChoice(at: NSEvent.mouseLocation) {
            choose(choice, from: session.layout)
        }
    }

    func setDuration(_ minutes: Int) {
        preferences.minutes = minutes
        session.resetTimer(minutes: minutes, now: Date())
        scheduleRestore()
    }

    func setStrength(_ value: Int) {
        preferences.strength = value
        for cover in windows.values { cover.alphaValue = CGFloat(preferences.strength) / 100 }
    }

    func toggleAwake() {
        keepAwake.toggle()
        updatePower()
    }

    private func updatePower() {
        if keepAwake && !windows.isEmpty {
            if awakeActivity == nil {
                awakeActivity = ProcessInfo.processInfo.beginActivity(
                    options: .idleDisplaySleepDisabled, reason: "Keep displays awake during this blackout session")
            }
        } else if let activity = awakeActivity {
            ProcessInfo.processInfo.endActivity(activity)
            awakeActivity = nil
        }
    }

    private func scheduleRestore() {
        timer?.invalidate()
        timer = nil
        guard let deadline = session.deadline else { return }
        let timeout = Timer(fire: deadline, interval: 0, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.session.expire(at: Date())
            self.render()
        }
        timer = timeout
        RunLoop.main.add(timeout, forMode: .common)
    }

    private func updateStatus() {
        let count = session.covered.count
        let status = count == 0 ? "Blackout" : "Blackout · \(count) covered"
        let symbol = count == 0 ? "moon.fill" : "moon.circle.fill"
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: status)
        item.button?.toolTip = status
        item.button?.setAccessibilityLabel(status)
    }

    private func render() {
        let hadWindows = !windows.isEmpty
        let layout = session.layout
        let active = session.covered
        for id in Set(windows.keys).subtracting(active) {
            windows.removeValue(forKey: id)?.orderOut(nil)
        }
        for (index, display) in layout.displays.enumerated()
            where active.contains(display.id) && windows[display.id] == nil {
            let window = Cover(display: display, label: layout.label(at: index)) { [weak self] in
                self?.choose(.restore(display.id), from: layout)
            }
            window.restoreAll = { [weak self] in self?.restoreAll() }
            window.alphaValue = CGFloat(preferences.strength) / 100
            windows[display.id] = window
            window.orderFrontRegardless()
        }

        if active.isEmpty {
            restoreShortcut.stop()
            if hadWindows { keepAwake = false }
        } else {
            restoreShortcut.start()
        }

        let allCovered = !active.isEmpty && active == layout.ids
        for panel in windows.values { panel.acceptsEscape = allCovered }
        if allCovered {
            if !windows.values.contains(where: { $0.isKeyWindow }) {
                let front = NSWorkspace.shared.frontmostApplication
                if front != NSRunningApplication.current { previousApp = front }
                activate()
                windows.values.first?.makeKeyAndOrderFront(nil)
            }
        } else {
            // Return typing to the previous app as soon as one desktop is usable.
            if NSApp.isActive, let previousApp, !previousApp.isTerminated {
                previousApp.activate(options: [])
            }
            previousApp = nil
        }
        updateStatus()
        updatePower()
        scheduleRestore()
    }

    func activate() {
        if #available(macOS 14, *) { NSApp.activate() }
        else { NSApp.activate(ignoringOtherApps: true) }
    }
}
