import AppKit
import ColorSync

typealias DisplayID = CGDirectDisplayID

/// A snapshot, never a cached NSScreen. AppKit frames are global points, not pixels.
struct Display: Equatable {
    let id: DisplayID
    let name: String
    let frame: CGRect
    let scale: CGFloat
    let rotation: Int
    let builtIn: Bool
    var mirrored: Bool
    let uuid: String?

    var details: String {
        var parts = ["\(Int(frame.width)) × \(Int(frame.height)) pt"]
        if builtIn { parts.append("Built-in") }
        if mirrored { parts.append("Mirrored") }
        if rotation != 0 { parts.append("\(rotation)°") }
        return parts.joined(separator: " · ")
    }
}

struct Layout: Equatable {
    private(set) var displays: [Display]
    var ids: Set<DisplayID> { Set(displays.map(\.id)) }
    var builtIns: Set<DisplayID> { Set(displays.filter(\.builtIn).map(\.id)) }

    init(_ input: [Display]) {
        // The first NSScreen is primary. Sort the others spatially for predictable numbers.
        var result: [Display] = []
        for display in input {
            guard display.id != 0, display.frame.width > 0, display.frame.height > 0 else {
                displays = []
                return
            }
            if let index = result.firstIndex(where: { $0.id == display.id || $0.frame == display.frame }) {
                // Some mirror configurations provide multiple entries for a single desktop.
                result[index].mirrored = true
            } else {
                result.append(display)
            }
        }
        displays = Array(result.prefix(1)) + result.dropFirst().sorted {
            if $0.frame.minX != $1.frame.minX { return $0.frame.minX < $1.frame.minX }
            if $0.frame.maxY != $1.frame.maxY { return $0.frame.maxY > $1.frame.maxY }
            return $0.id < $1.id
        }
    }

    static func current() -> Layout {
        let screens = NSScreen.screens
        let displays = screens.compactMap { screen -> Display? in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                  number.uint32Value != 0 else { return nil }
            let original = number.uint32Value
            let source = CGDisplayMirrorsDisplay(original)
            let id = source == kCGNullDirectDisplay ? original : source
            let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue()
            return Display(
                id: id, name: screen.localizedName.isEmpty ? "Display" : screen.localizedName,
                frame: screen.frame, scale: screen.backingScaleFactor,
                rotation: Int(CGDisplayRotation(id).rounded()), builtIn: CGDisplayIsBuiltin(id) != 0,
                mirrored: source != 0 || CGDisplayIsInMirrorSet(id) != 0,
                uuid: uuid.map { CFUUIDCreateString(nil, $0) as String }
            )
        }
        // A partial snapshot during hot-plug must never drive a group action.
        return displays.count == screens.count ? Layout(displays) : Layout([])
    }

    func label(at index: Int) -> String {
        let display = displays[index]
        let number = displays.count > 1 ? "\(index + 1) · " : ""
        var roles: [String] = []
        if index == 0 && displays.count > 1 { roles.append("Main") }
        if display.mirrored { roles.append("Mirrored") }
        return number + display.name + (roles.isEmpty ? "" : " (\(roles.joined(separator: ", ")))")
    }

    var report: String {
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        var lines = ["Dell Shade \(version) · \(os)", "Separate Spaces: \(NSScreen.screensHaveSeparateSpaces)"]
        for (i, display) in displays.enumerated() {
            let origin = display.frame.origin
            let role = i == 0 ? " (main)" : ""
            lines.append("#\(i + 1)\(role) · \(display.details) · origin \(Int(origin.x)),\(Int(origin.y)) · scale \(display.scale)")
        }
        return lines.joined(separator: "\n")
    }
}

/// A manually recalled set. Do not guess by monitor name, screen order or transient ID.
struct SavedSet: Codable, Equatable {
    let name: String
    let uuids: Set<String>

    init?(name: String, selection: Set<DisplayID>, in layout: Layout) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !selection.isEmpty, selection.isSubset(of: layout.ids) else { return nil }
        self.name = trimmed
        uuids = Set(layout.displays.filter { selection.contains($0.id) }.compactMap(\.uuid))
        guard uuids.count == selection.count, resolve(in: layout) == selection else { return nil }
    }

    func resolve(in layout: Layout) -> Set<DisplayID>? {
        guard !uuids.isEmpty else { return nil }
        var result: Set<DisplayID> = []
        for uuid in uuids {
            let matches = layout.displays.filter { $0.uuid == uuid }
            guard !uuid.isEmpty, matches.count == 1, !matches[0].mirrored else { return nil }
            result.insert(matches[0].id)
        }
        return result
    }
}
