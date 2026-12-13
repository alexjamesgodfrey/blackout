import Foundation
import XCTest
@testable import DellShade

final class PreferencesTests: XCTestCase {
    private let layout = Layout([
        monitor(1, builtIn: true, uuid: "laptop"),
        monitor(2, uuid: "left"),
        monitor(3, uuid: "right")
    ])

    private func isolatedDefaults() throws -> UserDefaults {
        let suite = "DellShadeTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }

    func testRecallUsesUUIDsAcrossReorderingRenamingAndNewDisplayIDs() throws {
        let set = try XCTUnwrap(SavedSet(name: "  Desk\n", selection: [1, 3], in: layout))
        XCTAssertEqual(set.name, "Desk")
        XCTAssertEqual(set.uuids, ["laptop", "right"])
        let rearranged = Layout([
            monitor(41, name: "New name", x: 0, uuid: "right"),
            monitor(12, x: -1920, builtIn: true, uuid: "laptop"),
            monitor(1, x: 1920, uuid: "left")
        ])
        XCTAssertEqual(set.resolve(in: rearranged), [12, 41])
    }

    func testBlankNamesAndUnknownOrAmbiguousSelectionsAreRejected() {
        XCTAssertNil(SavedSet(name: " \n\t", selection: [1], in: layout))
        XCTAssertNil(SavedSet(name: "Empty", selection: [], in: layout))
        XCTAssertNil(SavedSet(name: "Missing", selection: [1, 9], in: layout))
        for screen in [monitor(1), monitor(1, uuid: ""), monitor(1, mirrored: true, uuid: "a")] {
            XCTAssertNil(SavedSet(name: "Desk", selection: [1], in: Layout([screen])))
        }
        let ambiguous = Layout([monitor(1, uuid: "same"), monitor(2, uuid: "same")])
        XCTAssertNil(SavedSet(name: "One", selection: [1], in: ambiguous))
        XCTAssertNil(SavedSet(name: "Both", selection: [1, 2], in: ambiguous))
    }

    func testUnavailableAmbiguousOrMirroredDisplayPreventsPartialRecall() throws {
        let set = try XCTUnwrap(SavedSet(name: "Desk", selection: [2, 3], in: layout))
        let left = monitor(2, uuid: "left")
        let right = monitor(3, uuid: "right")
        XCTAssertNil(set.resolve(in: Layout([left])))
        XCTAssertNil(set.resolve(in: Layout([left, monitor(3, uuid: "replacement")])))
        XCTAssertNil(set.resolve(in: Layout([left, right, monitor(4, uuid: "right")])))
        XCTAssertNil(set.resolve(in: Layout([left, monitor(3, mirrored: true, uuid: "right")])))
        XCTAssertEqual(set.resolve(in: Layout([left, right, monitor(4)])), [2, 3])
    }

    func testSavedSetsPersistInOrderAndCanBeRemoved() throws {
        let defaults = try isolatedDefaults()
        let preferences = Preferences(defaults: defaults)
        XCTAssertTrue(preferences.sets.isEmpty)
        let office = try XCTUnwrap(SavedSet(name: "Office", selection: [1], in: layout))
        let home = try XCTUnwrap(SavedSet(name: "Home", selection: [2, 3], in: layout))
        preferences.sets = [office, home]
        let reread = Preferences(defaults: defaults)
        XCTAssertEqual(reread.sets, [office, home])
        XCTAssertEqual(reread.sets.last?.resolve(in: layout), [2, 3])
        reread.sets = [home]
        XCTAssertEqual(preferences.sets, [home])
        reread.sets = []
        XCTAssertTrue(preferences.sets.isEmpty)
    }

    func testDurationsAndStrengthsRoundTripAndInvalidPreferencesFallBack() throws {
        let defaults = try isolatedDefaults()
        let preferences = Preferences(defaults: defaults)
        XCTAssertEqual(preferences.minutes, 0)
        XCTAssertEqual(preferences.strength, 100)
        for minutes in Preferences.durations {
            preferences.minutes = minutes
            XCTAssertEqual(Preferences(defaults: defaults).minutes, minutes)
        }
        for strength in Preferences.strengths {
            preferences.strength = strength
            XCTAssertEqual(Preferences(defaults: defaults).strength, strength)
        }
        preferences.minutes = -1
        preferences.strength = 101
        defaults.set(Data("invalid json".utf8), forKey: "savedSets")
        XCTAssertEqual(preferences.minutes, 0)
        XCTAssertEqual(preferences.strength, 100)
        XCTAssertTrue(preferences.sets.isEmpty)
    }
}
