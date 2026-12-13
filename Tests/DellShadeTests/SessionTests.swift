import Foundation
import XCTest
@testable import DellShade

final class SessionTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_700_000_000)
    private let layout = Layout([monitor(1, builtIn: true), monitor(2), monitor(3)])

    func testPointerToggleUsesGlobalPointsAndIgnoresGaps() {
        let stacked = Layout([monitor(1, scale: 2), monitor(2, x: -1080, y: -400, width: 1080, height: 1920)])
        var session = Session()
        session.refresh(stacked)
        XCTAssertNil(session.pointerChoice(at: CGPoint(x: 1, y: -10)))
        for (point, expected) in [(CGPoint(x: -1, y: -200), DisplayID(2)), (.zero, DisplayID(1))] {
            guard let first = session.pointerChoice(at: point) else { return XCTFail("Missing target") }
            session.apply(first, from: stacked, minutes: 0, now: start)
            XCTAssertEqual(session.covered, [expected])
            guard let second = session.pointerChoice(at: point) else { return XCTFail("Missing restore") }
            session.apply(second, from: stacked, minutes: 0, now: start)
            XCTAssertTrue(session.covered.isEmpty)
        }
    }

    func testIndependentCoversAndRestoresAreIdempotent() {
        var session = Session()
        session.refresh(layout)
        for id: DisplayID in [1, 2, 1] {
            session.apply(.cover(id), from: layout, minutes: 0, now: start)
        }
        XCTAssertEqual(session.covered, [1, 2])
        for _ in 0..<2 {
            session.apply(.restore(1), from: layout, minutes: 0, now: start)
            XCTAssertEqual(session.covered, [2])
        }
        XCTAssertNil(session.deadline)
    }

    func testGroupsReplacePreviousMask() {
        var session = Session()
        session.refresh(layout)
        session.apply(.replace(layout.ids), from: layout, minutes: 1, now: start)
        XCTAssertEqual(session.covered, [1, 2, 3])
        session.apply(.keepOnly(2), from: layout, minutes: 1, now: start)
        XCTAssertEqual(session.covered, [1, 3])
        session.apply(.replace(layout.builtIns), from: layout, minutes: 1, now: start)
        XCTAssertEqual(session.covered, [1])
        session.apply(.replace(layout.ids.subtracting(layout.builtIns)), from: layout, minutes: 1, now: start)
        XCTAssertEqual(session.covered, [2, 3])
        session.apply(.replace([]), from: layout, minutes: 1, now: start)
        XCTAssertTrue(session.covered.isEmpty)
        XCTAssertNil(session.deadline)
    }

    func testKeepOnlySingleDisplayRestoresIt() {
        let single = Layout([monitor(1)])
        var session = Session()
        session.refresh(single)
        session.apply(.cover(1), from: single, minutes: 5, now: start)
        session.apply(.keepOnly(1), from: single, minutes: 5, now: start)
        XCTAssertTrue(session.covered.isEmpty)
        XCTAssertNil(session.deadline)
    }

    func testUnknownTargetsCannotPartiallyReplaceAnExistingMask() {
        var session = Session()
        session.refresh(layout)
        session.apply(.cover(2), from: layout, minutes: 1, now: start)
        let invalid: [Choice] = [.cover(99), .restore(99), .keepOnly(99), .replace([1, 99])]
        for choice in invalid {
            session.apply(choice, from: layout, minutes: 5, now: start)
            XCTAssertEqual(session.covered, [2])
            XCTAssertEqual(session.deadline, start.addingTimeInterval(60))
        }
    }

    func testUnchangedLayoutKeepsCoversAndDeadlineButTopologyChangesClearBoth() {
        let changes = [
            Layout([]),
            Layout([monitor(1, builtIn: true)]),
            Layout([monitor(1, builtIn: true), monitor(2, scale: 2), monitor(3)]),
            Layout([monitor(1, builtIn: true), monitor(2, x: -1920), monitor(3)]),
            Layout([monitor(1, builtIn: true), monitor(2, rotation: 180), monitor(3)]),
            Layout([monitor(1, builtIn: true), monitor(2, mirrored: true), monitor(3)]),
            Layout([monitor(1, builtIn: true), monitor(2, uuid: "replacement"), monitor(3)])
        ]
        for change in changes {
            var session = Session()
            XCTAssertTrue(session.refresh(layout))
            session.apply(.cover(2), from: layout, minutes: 5, now: start)
            XCTAssertFalse(session.refresh(Layout([monitor(1, builtIn: true), monitor(3), monitor(2)])))
            XCTAssertEqual(session.covered, [2])
            XCTAssertEqual(session.deadline, start.addingTimeInterval(300))
            XCTAssertTrue(session.refresh(change))
            XCTAssertTrue(session.covered.isEmpty)
            XCTAssertNil(session.deadline)
        }
    }

    func testStaleMenuChoicesCannotChangeNewSessionEvenWithReusedIDs() {
        var session = Session()
        session.refresh(layout)
        let updated = Layout([monitor(1, builtIn: true), monitor(2, uuid: "new"), monitor(3)])
        session.refresh(updated)
        session.apply(.cover(2), from: updated, minutes: 5, now: start)
        let stale: [Choice] = [.cover(1), .restore(2), .keepOnly(2), .replace([3])]
        for choice in stale {
            session.apply(choice, from: layout, minutes: 0, now: start)
            XCTAssertEqual(session.covered, [2])
            XCTAssertEqual(session.deadline, start.addingTimeInterval(300))
        }
    }

    func testEditingSelectionPreservesFirstDeadlineAndExpiryIsInclusive() {
        var session = Session()
        session.refresh(layout)
        session.apply(.cover(1), from: layout, minutes: 1, now: start)
        let later = start.addingTimeInterval(30)
        session.apply(.cover(2), from: layout, minutes: 1, now: later)
        session.apply(.restore(1), from: layout, minutes: 1, now: later)
        session.apply(.replace([1, 3]), from: layout, minutes: 1, now: later)
        session.expire(at: start.addingTimeInterval(59))
        XCTAssertEqual(session.covered, [1, 3])
        session.expire(at: start.addingTimeInterval(60))
        XCTAssertTrue(session.covered.isEmpty)
        XCTAssertNil(session.deadline)
        session.apply(.restore(1), from: layout, minutes: 1, now: start.addingTimeInterval(65))
        XCTAssertTrue(session.covered.isEmpty)
        XCTAssertNil(session.deadline)
    }

    func testTimerCanBeDisabledRestartedOrClearedByLastRestore() {
        var session = Session()
        session.refresh(layout)
        session.resetTimer(minutes: 5, now: start)
        XCTAssertNil(session.deadline)
        session.apply(.cover(1), from: layout, minutes: 5, now: start)
        session.resetTimer(minutes: 0, now: start)
        let later = start.addingTimeInterval(3600)
        session.expire(at: later)
        XCTAssertEqual(session.covered, [1])
        session.resetTimer(minutes: 15, now: later)
        XCTAssertEqual(session.deadline, later.addingTimeInterval(900))
        session.apply(.restore(1), from: layout, minutes: 15, now: later)
        XCTAssertNil(session.deadline)
        session.apply(.cover(3), from: layout, minutes: 1, now: later)
        session.expire(at: later.addingTimeInterval(3600))
        XCTAssertTrue(session.covered.isEmpty)
        XCTAssertNil(session.deadline)
    }
}
