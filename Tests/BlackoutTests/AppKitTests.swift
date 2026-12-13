import AppKit
import XCTest
@testable import Blackout

/// Exercise real AppKit objects without putting a cover on the user's desktop.
final class AppKitTests: XCTestCase {
    @MainActor
    func testHiddenCoverConsumesClickAndEscapeHasSeparateAction() async throws {
        _ = NSApplication.shared
        let screen = monitor(5, x: -1080, y: -340, width: 1080, height: 1920, rotation: 90)
        var clicks = 0
        var restores = 0
        let cover = Cover(display: screen, label: "2 · Monitor") { clicks += 1 }
        cover.restoreAll = { restores += 1 }
        XCTAssertFalse(cover.isVisible)
        XCTAssertFalse(cover.hidesOnDeactivate)
        XCTAssertFalse(cover.canBecomeKey)
        XCTAssertEqual(cover.frame, screen.frame)
        XCTAssertEqual(cover.level, .screenSaver)
        XCTAssertTrue(cover.collectionBehavior.contains([.fullScreenAuxiliary, .canJoinAllSpaces]))
        let view = try XCTUnwrap(cover.contentView as? BlackView)
        XCTAssertTrue(view.acceptsFirstMouse(for: nil))
        XCTAssertEqual(view.accessibilityLabel(), "Restore 2 · Monitor")
        let click = try XCTUnwrap(NSEvent.mouseEvent(with: .leftMouseDown, location: .zero,
            modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 1,
            clickCount: 1, pressure: 1))
        view.mouseDown(with: click)
        XCTAssertEqual(clicks, 1)
        XCTAssertEqual(restores, 0)
        cover.acceptsEscape = true
        XCTAssertTrue(cover.canBecomeKey)
        let escape = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: 0, windowNumber: 0, context: nil, characters: "\u{1b}",
            charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53))
        cover.keyDown(with: escape)
        XCTAssertEqual(restores, 1)
        XCTAssertEqual(clicks, 1)
    }

    @MainActor
    func testMenuUpdatesAcrossLayoutsAndSessions() async throws {
        _ = NSApplication.shared
        let suite = "BlackoutTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let appDelegate = BlackoutApp(preferences: Preferences(defaults: defaults))
        var session = Session()
        let menu = NSMenu()
        menu.autoenablesItems = false
        appDelegate.populate(menu, session: session)
        XCTAssertNotNil(menu.item(withTitle: "Quit Blackout"))
        XCTAssertFalse(try XCTUnwrap(menu.item(withTitle: "No displays available")).isEnabled)
        let layout = Layout([monitor(1, builtIn: true, uuid: "a"), monitor(2, uuid: "b"), monitor(3, uuid: "c")])
        session.refresh(layout)
        session.apply(.cover(2), from: layout, minutes: 1, now: Date())
        appDelegate.populate(menu, session: session)
        XCTAssertNotNil(menu.item(withTitle: "Restore 2 · Monitor"))
        XCTAssertNotNil(menu.item(withTitle: "Black Out 3 · Monitor"))
        XCTAssertNotNil(menu.item(withTitle: "Black Out External Displays"))
        XCTAssertEqual(menu.item(withTitle: "Keep Only")?.submenu?.items.count, 3)
        XCTAssertTrue(menu.items.contains { $0.title.hasPrefix("Restoring at") })
        let sets = try XCTUnwrap(menu.item(withTitle: "Saved Sets")?.submenu)
        XCTAssertTrue(try XCTUnwrap(sets.item(withTitle: "Save Current Selection…")).isEnabled)
        let options = try XCTUnwrap(menu.item(withTitle: "Options")?.submenu)
        let darkness = try XCTUnwrap(options.items.first?.submenu)
        darkness.performActionForItem(at: darkness.indexOfItem(withTitle: "75%"))
        XCTAssertEqual(appDelegate.preferences.strength, 75)

        session.refresh(Layout([monitor(1, mirrored: true)]))
        appDelegate.populate(menu, session: session)
        XCTAssertNotNil(menu.item(withTitle: "Dim Monitor (Mirrored)"))
        XCTAssertNil(menu.item(withTitle: "Black Out External Displays"))
        XCTAssertNil(menu.item(withTitle: "Keep Only"))
        XCTAssertFalse(menu.items.contains { $0.title.hasPrefix("Restore") })
    }

    @MainActor
    func testCurrentDisplaySnapshot() async throws {
        _ = NSApplication.shared
        guard let first = NSScreen.screens.first else { throw XCTSkip("No graphical session") }
        let layout = Layout.current()
        XCTAssertEqual(layout.displays.first?.frame, first.frame)
        XCTAssertFalse(layout.ids.contains(0))
        XCTAssertEqual(layout.ids.count, layout.displays.count)
        print("Current desktop snapshot\n\(layout.report)")
    }
}
