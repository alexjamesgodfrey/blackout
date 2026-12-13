import AppKit

private final class CommandItem: NSMenuItem {
    private var run: (() -> Void)?

    init(_ title: String, icon: String? = nil, enabled: Bool = true, run: (() -> Void)?) {
        self.run = run
        super.init(title: title, action: #selector(performCommand), keyEquivalent: "")
        target = self
        isEnabled = enabled
        if let icon { image = NSImage(systemSymbolName: icon, accessibilityDescription: nil) }
    }

    required init(coder: NSCoder) { fatalError("Menu items are created in code") }
    @objc private func performCommand() { run?() }
}

private extension NSMenu {
    @discardableResult
    func command(_ title: String, icon: String? = nil, enabled: Bool = true,
                 run: (() -> Void)? = nil) -> NSMenuItem {
        let item = CommandItem(title, icon: icon, enabled: enabled, run: run)
        addItem(item)
        return item
    }

    func group(_ title: String, icon: String? = nil) -> NSMenu {
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        command(title, icon: icon).submenu = menu
        return menu
    }
}

extension BlackoutApp {
    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
        populate(menu, session: session)
    }

    func populate(_ menu: NSMenu, session: Session) {
        menu.removeAllItems()
        let layout = session.layout
        let active = session.covered
        let verb = preferences.strength == 100 ? "Black Out" : "Dim"
        if !active.isEmpty {
            let title = restoreShortcut.registered ? "Restore All     \(restoreShortcut.command.label)" : "Restore All"
            menu.command(title, icon: "sun.max") { [weak self] in self?.restoreAll() }
            if let deadline = session.deadline {
                let time = DateFormatter.localizedString(from: deadline, dateStyle: .none, timeStyle: .short)
                menu.command("Restoring at \(time)", enabled: false)
            }
            menu.addItem(.separator())
        }

        if layout.displays.isEmpty { menu.command("No displays available", enabled: false) }
        for (index, display) in layout.displays.enumerated() {
            let covered = active.contains(display.id)
            let action = covered ? "Restore" : verb
            let icon = covered ? "sun.max" : (display.builtIn ? "laptopcomputer" : "display")
            menu.command("\(action) \(layout.label(at: index))", icon: icon) { [weak self] in
                self?.choose(covered ? .restore(display.id) : .cover(display.id), from: layout)
            }.toolTip = display.details
        }
        if layout.displays.count > 1 {
            menu.command("Identify Displays", icon: "number.square") { [weak self] in self?.identify() }
            menu.addItem(.separator())
            menu.command("\(verb) All", icon: "moon.fill", enabled: active != layout.ids) { [weak self] in
                self?.choose(.replace(layout.ids), from: layout)
            }
            let keep = menu.group("Keep Only", icon: "display.2")
            for (index, display) in layout.displays.enumerated() {
                keep.command(layout.label(at: index)) { [weak self] in
                    self?.choose(.keepOnly(display.id), from: layout)
                }
            }
            let external = layout.ids.subtracting(layout.builtIns)
            if !layout.builtIns.isEmpty && !external.isEmpty && !layout.displays.contains(where: \.mirrored) {
                menu.command("\(verb) External Displays") { [weak self] in
                    self?.choose(.replace(external), from: layout)
                }
            }
        }
        menu.addItem(.separator())
        if layout.displays.count > 1 || !preferences.sets.isEmpty {
            populateSets(menu.group("Saved Sets", icon: "square.stack"), layout, active)
        }
        let options = menu.group("Options", icon: "slider.horizontal.3")
        populateOptions(options)
        menu.command("Click a cover to restore it", enabled: false)
        if active.isEmpty {
            menu.command("Esc restores all when every screen is covered", enabled: false)
        } else if !restoreShortcut.registered {
            menu.command("Shortcut busy · Reopen Blackout to restore all", enabled: false)
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Blackout", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q").target = NSApp
    }

    private func populateOptions(_ menu: NSMenu) {
        let strength = menu.group("Darkness · \(preferences.strength)%")
        for value in Preferences.strengths {
            let label = value == 100 ? "100% · Blackout" : "\(value)%"
            strength.command(label) { [weak self] in self?.setStrength(value) }
                .state = value == preferences.strength ? .on : .off
        }
        let duration = preferences.minutes
        let timer = menu.group("Auto-Restore · " + (duration == 0 ? "Off" : "\(duration) min"))
        for minutes in Preferences.durations {
            timer.command(minutes == 0 ? "Off" : "\(minutes) min") { [weak self] in self?.setDuration(minutes) }
                .state = minutes == duration ? .on : .off
        }
        let conflict = preferences.pointerShortcut && !pointerShortcut.registered
        let shortcutTitle = "Toggle Display Under Pointer · \(pointerShortcut.command.label)" + (conflict ? " (Busy)" : "")
        menu.command(shortcutTitle) { [weak self] in self?.togglePointerShortcut() }
            .state = preferences.pointerShortcut ? .on : .off
        let awake = menu.command("Keep Displays Awake This Session") { [weak self] in self?.toggleAwake() }
        awake.state = keepAwake ? .on : .off
        awake.toolTip = "Prevents idle display and system sleep while covered. Resets after the last restore."
        menu.addItem(.separator())
        menu.command("Copy Display Report") { [weak self] in
            self?.refresh()
            guard let report = self?.session.layout.report else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(report, forType: .string)
        }.toolTip = "Copies desktop geometry and software versions without display names, serial numbers or UUIDs."
    }

    private func populateSets(_ menu: NSMenu, _ layout: Layout, _ active: Set<DisplayID>) {
        let sets = preferences.sets
        for set in sets {
            let resolved = set.resolve(in: layout)
            let detail = resolved == layout.ids ? " (All Displays)" : ""
            let label = set.name + (resolved == nil ? " (Unavailable)" : detail)
            menu.command(label, enabled: resolved != nil) { [weak self] in
                guard let resolved else { return }
                self?.choose(.replace(resolved), from: layout)
            }.state = resolved == active ? .on : .off
        }
        if !sets.isEmpty { menu.addItem(.separator()) }
        let canSave = active != layout.ids && SavedSet(name: "Selection", selection: active, in: layout) != nil
        let save = menu.command("Save Current Selection…", enabled: canSave) { [weak self] in
            self?.saveSet(layout, active)
        }
        save.toolTip = "Cover one or more uniquely identified, unmirrored displays first."
        if !sets.isEmpty {
            let forget = menu.group("Forget Set")
            for set in sets {
                forget.command(set.name) { [weak self] in self?.preferences.sets.removeAll { $0 == set } }
            }
        }
    }

    private func saveSet(_ layout: Layout, _ selection: Set<DisplayID>) {
        // A modal alert must never open behind a cover. Place it on a visible desktop.
        guard let display = layout.displays.first(where: { !selection.contains($0.id) }) else { return }
        let alert = NSAlert()
        alert.messageText = "Save display set"
        alert.informativeText = "Choose a name for these covered displays. Reusing a name replaces its set."
        let field = NSTextField(frame: CGRect(x: 0, y: 0, width: 260, height: 24))
        field.placeholderString = "Set name"
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        alert.layout()
        alert.window.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        alert.window.setFrameOrigin(CGPoint(x: display.frame.midX - alert.window.frame.width / 2,
                                            y: display.frame.midY - alert.window.frame.height / 2))
        activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        refresh()
        guard session.layout == layout, session.covered == selection,
              let set = SavedSet(name: field.stringValue, selection: selection, in: layout) else { return }
        var sets = preferences.sets.filter { $0.name != set.name }
        sets.append(set)
        preferences.sets = sets
    }
}
