import AppKit

private let overlayBehavior: NSWindow.CollectionBehavior = [
    .canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications, .stationary, .ignoresCycle
]

final class BlackView: NSView {
    var restore: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { restore?() }

    override func accessibilityPerformPress() -> Bool {
        restore?()
        return true
    }

    override func resetCursorRects() {
        // A global cursor hide would also hide the pointer on uncovered screens.
        let blank = NSCursor(image: NSImage(size: NSSize(width: 16, height: 16)), hotSpot: .zero)
        addCursorRect(bounds, cursor: blank)
    }
}

final class Cover: NSPanel {
    var restoreAll: (() -> Void)?
    var acceptsEscape = false
    override var canBecomeKey: Bool { acceptsEscape }

    init(display: Display, label: String, onClick: @escaping () -> Void) {
        super.init(contentRect: display.frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        hidesOnDeactivate = false
        worksWhenModal = true
        becomesKeyOnlyIfNeeded = true
        backgroundColor = .black
        isOpaque = true
        hasShadow = false
        isMovable = false
        canHide = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        level = .screenSaver
        collectionBehavior = overlayBehavior

        let view = BlackView(frame: CGRect(origin: .zero, size: display.frame.size))
        view.restore = onClick
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.button)
        view.setAccessibilityLabel("Restore \(label)")
        contentView = view
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { restoreAll?() }
    }

    override func cancelOperation(_ sender: Any?) { restoreAll?() }
}

/// Temporary labels never claim focus, block clicks, or remain after unplugging.
final class Identifiers {
    private var badges: [NSPanel] = []
    private var timer: Timer?

    func show(_ layout: Layout) {
        dismiss()
        for (index, display) in layout.displays.enumerated() {
            let width = min(400, display.frame.width)
            let frame = CGRect(x: display.frame.midX - width / 2, y: display.frame.midY - 76,
                               width: width, height: 152)
            let badge = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
            badge.collectionBehavior = overlayBehavior
            badge.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
            badge.isOpaque = false
            badge.backgroundColor = .clear
            badge.ignoresMouseEvents = true
            badge.hidesOnDeactivate = false
            badge.isMovable = false
            badge.isReleasedWhenClosed = false
            let view = NSView(frame: CGRect(origin: .zero, size: frame.size))
            view.wantsLayer = true
            view.layer?.backgroundColor = NSColor(white: 0.08, alpha: 0.96).cgColor
            view.layer?.cornerRadius = 22

            func label(_ text: String, _ y: CGFloat, _ size: CGFloat, _ weight: NSFont.Weight) {
                let field = NSTextField(labelWithString: text)
                field.font = .systemFont(ofSize: size, weight: weight)
                field.alignment = .center
                field.textColor = .white
                field.lineBreakMode = .byTruncatingTail
                field.frame = CGRect(x: 12, y: y, width: width - 24, height: size * 1.4)
                view.addSubview(field)
            }
            label("\(index + 1)", 68, 52, .bold)
            label(display.name, 42, 18, .semibold)
            label(display.details, 16, 14, .regular)
            badge.contentView = view
            badge.orderFrontRegardless()
            badges.append(badge)
        }
        let timeout = Timer(timeInterval: 3, repeats: false) { [weak self] _ in self?.dismiss() }
        timer = timeout
        RunLoop.main.add(timeout, forMode: .common)
    }

    func dismiss() {
        timer?.invalidate()
        timer = nil
        badges.forEach { $0.orderOut(nil) }
        badges.removeAll()
    }
}
