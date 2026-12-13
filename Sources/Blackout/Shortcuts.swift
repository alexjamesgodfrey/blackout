import AppKit
import Carbon.HIToolbox

/// Register only the requested chords. No global input monitor or event tap.
final class Shortcut {
    enum Command: UInt32 {
        case restore = 1
        case pointer = 2

        var code: UInt32 { UInt32(self == .restore ? kVK_ANSI_R : kVK_ANSI_B) }
        var label: String { self == .restore ? "⌃⇧⌘R" : "⌃⇧⌘B" }
    }

    private static let signature: OSType = 0x424C4B54  // BLKT
    let command: Command
    private var handler: EventHandlerRef?
    private var key: EventHotKeyRef?
    private let action: () -> Void
    var registered: Bool { key != nil }

    init(_ command: Command, action: @escaping () -> Void) {
        self.command = command
        self.action = action
    }

    func start() {
        if registered { return }
        let target = GetApplicationEventTarget()
        let context = Unmanaged.passUnretained(self).toOpaque()
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let result = InstallEventHandler(target, { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier)
            let shortcut = Unmanaged<Shortcut>.fromOpaque(context).takeUnretainedValue()
            guard status == noErr, identifier.signature == Shortcut.signature,
                  identifier.id == shortcut.command.rawValue else {
                return OSStatus(eventNotHandledErr)
            }
            DispatchQueue.main.async {
                if shortcut.registered { shortcut.action() }
            }
            return noErr
        }, 1, &type, context, &handler)
        guard result == noErr else { return }
        let id = EventHotKeyID(signature: Shortcut.signature, id: command.rawValue)
        let modifiers = UInt32(controlKey | shiftKey | cmdKey)
        if RegisterEventHotKey(command.code, modifiers, id, target,
                               OptionBits(kEventHotKeyExclusive), &key) != noErr {
            stop()
        }
    }

    func stop() {
        if let key { UnregisterEventHotKey(key) }
        if let handler { RemoveEventHandler(handler) }
        key = nil
        handler = nil
    }

    deinit { stop() }
}
