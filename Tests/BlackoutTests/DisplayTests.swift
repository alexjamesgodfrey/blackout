import Foundation
import XCTest
@testable import Blackout

// Synthetic screens in AppKit points. The default layout extends to the right.
func monitor(
    _ id: DisplayID, name: String = "Monitor", x: CGFloat? = nil, y: CGFloat = 0,
    width: CGFloat = 1920, height: CGFloat = 1080, scale: CGFloat = 1, rotation: Int = 0,
    builtIn: Bool = false, mirrored: Bool = false, uuid: String? = nil
) -> Display {
    Display(
        id: id, name: name,
        frame: CGRect(x: x ?? (CGFloat(id) - 1) * 1920, y: y, width: width, height: height),
        scale: scale, rotation: rotation, builtIn: builtIn, mirrored: mirrored, uuid: uuid
    )
}

final class DisplayTests: XCTestCase {
    func testEmptyAndIncompleteLayoutsHaveNoTargets() {
        XCTAssertTrue(Layout([]).ids.isEmpty)
        for invalid in [monitor(0), monitor(2, width: 0), monitor(2, height: 0)] {
            XCTAssertTrue(Layout([monitor(1), invalid]).displays.isEmpty)
        }
    }

    func testSingleExternalMonitorWithLidClosed() {
        let layout = Layout([monitor(7, name: "Ultrawide", x: 0, width: 3840, height: 1600, scale: 2)])
        XCTAssertEqual(layout.label(at: 0), "Ultrawide")
        XCTAssertTrue(layout.builtIns.isEmpty)
        XCTAssertEqual(layout.displays.first?.details, "3840 × 1600 pt")
    }

    func testPrimaryFirstThenLeftToRightAndTopToBottom() {
        let main = monitor(4, x: 0, scale: 2, builtIn: true)
        let left = monitor(3, x: -1080, width: 1080, height: 1920, rotation: 90)
        let above = monitor(1, x: 0, y: 1080)
        let below = monitor(2, x: 0, y: -1080)
        let right = monitor(5, x: 1920)
        let layout = Layout([main, right, below, left, above])
        XCTAssertEqual(layout.displays, [main, left, above, below, right])
        XCTAssertEqual(layout.builtIns, [4])
        XCTAssertEqual(layout.label(at: 0), "1 · Monitor (Main)")
        XCTAssertEqual(layout.label(at: 1), "2 · Monitor")
        XCTAssertEqual(left.details, "1080 × 1920 pt · 90°")
        XCTAssertEqual(Layout([main, left, right, above, below]), layout)
    }

    func testMirrorSourceOrCoincidentFrameProducesOneTargetAlongsideExtendedScreen() {
        for clone in [monitor(1, x: -1920), monitor(2, x: 0)] {
            let layout = Layout([monitor(1), clone, monitor(3)])
            XCTAssertEqual(layout.ids, [1, 3])
            XCTAssertEqual(layout.displays.count, 2)
            XCTAssertEqual(layout.label(at: 0), "1 · Monitor (Main, Mirrored)")
            XCTAssertFalse(layout.displays[1].mirrored)
        }
    }

    func testAlreadyMirroredSingleTargetKeepsWarning() {
        let layout = Layout([monitor(1, builtIn: true, mirrored: true)])
        XCTAssertEqual(layout.label(at: 0), "Monitor (Mirrored)")
        XCTAssertEqual(layout.displays[0].details, "1920 × 1080 pt · Built-in · Mirrored")
    }

    func testReportDescribesGeometryWithoutDisclosingNamesOrIdentifiers() {
        let layout = Layout([
            monitor(1, name: "Private name", scale: 2, builtIn: true, uuid: "private-uuid"),
            monitor(2, x: -1920, y: -500, rotation: 180)
        ])
        let report = layout.report
        XCTAssertTrue(report.hasPrefix("Blackout "))
        XCTAssertTrue(report.contains("#1 (main)"))
        XCTAssertTrue(report.contains("origin -1920,-500"))
        XCTAssertTrue(report.contains("180°"))
        XCTAssertFalse(report.contains("Private name"))
        XCTAssertFalse(report.contains("private-uuid"))
    }
}
