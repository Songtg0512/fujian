import AppKit
import Carbon
import Foundation
import FuJianCore

@MainActor
final class GlobalHotKey {
    private static let signature: OSType = 0x46554A4E // FUJN
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private let hotKeyIDValue: UInt32
    private let action: () -> Void

    init?(
        id: UInt32,
        binding: HotKeyBinding,
        action: @escaping () -> Void
    ) {
        self.hotKeyIDValue = id
        self.action = action

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData -> OSStatus in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                let manager = Unmanaged<GlobalHotKey>
                    .fromOpaque(userData)
                    .takeUnretainedValue()
                guard GlobalHotKey.identifier(in: event) == manager.hotKeyIDValue else {
                    return OSStatus(eventNotHandledErr)
                }
                DispatchQueue.main.async {
                    manager.fire()
                }
                return noErr
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )

        guard installStatus == noErr else { return nil }

        let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
        let registerStatus = RegisterEventHotKey(
            binding.keyCode,
            binding.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        guard registerStatus == noErr else {
            if let eventHandler {
                RemoveEventHandler(eventHandler)
                self.eventHandler = nil
            }
            return nil
        }
    }

    private func fire() {
        action()
    }

    static func identifier(in event: EventRef) -> UInt32? {
        guard GetEventClass(event) == OSType(kEventClassKeyboard),
              GetEventKind(event) == UInt32(kEventHotKeyPressed) else { return nil }
        var identifier = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &identifier
        )
        guard status == noErr, identifier.signature == signature else { return nil }
        return identifier.id
    }

    deinit {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandler {
            RemoveEventHandler(eventHandler)
        }
    }
}

enum HotKeyRecorderHelper {
    static func binding(from event: NSEvent) -> HotKeyBinding? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var carbonMods: UInt32 = 0
        var parts: [String] = []

        if flags.contains(.control) {
            carbonMods |= UInt32(controlKey)
            parts.append("⌃")
        }
        if flags.contains(.option) {
            carbonMods |= UInt32(optionKey)
            parts.append("⌥")
        }
        if flags.contains(.shift) {
            carbonMods |= UInt32(shiftKey)
            parts.append("⇧")
        }
        if flags.contains(.command) {
            carbonMods |= UInt32(cmdKey)
            parts.append("⌘")
        }

        // Require at least Command, Control, or Option so plain typing isn't hijacked.
        guard flags.contains(.command) || flags.contains(.control) || flags.contains(.option) else {
            return nil
        }

        let keyCode = UInt32(event.keyCode)
        guard let keyName = keyLabel(for: event.keyCode, characters: event.charactersIgnoringModifiers) else {
            return nil
        }
        parts.append(keyName)
        return HotKeyBinding(
            keyCode: keyCode,
            carbonModifiers: carbonMods,
            label: parts.joined(separator: " ")
        )
    }

    private static func keyLabel(for keyCode: UInt16, characters: String?) -> String? {
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Escape: return nil
        case kVK_Delete: return "⌫"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        default:
            guard let raw = characters?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !raw.isEmpty else { return nil }
            return raw.uppercased()
        }
    }
}
