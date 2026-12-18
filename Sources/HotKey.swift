import AppKit
import Carbon

private let hotKeyCallback: EventHandlerUPP = { _, _, userData in
    guard let userData else { return noErr }
    let hk = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
    hk.onPress?()
    return noErr
}

final class HotKey {
    var onPress: (() -> Void)?
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), hotKeyCallback, 1, &spec,
                            Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func register(keyCode: UInt32, modifiers: UInt32) {
        unregister()
        let id = EventHotKeyID(signature: OSType(0x434C4950), id: 1)
        RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &ref)
    }

    func unregister() {
        if let r = ref { UnregisterEventHotKey(r) }
        ref = nil
    }
}

/// Shortcut preferences (persisted in UserDefaults).
@MainActor
final class Prefs: ObservableObject {
    static let shared = Prefs()

    @Published var keyCode: UInt32
    @Published var modifiers: UInt32      // Carbon modifier mask
    @Published var keyLabel: String

    private init() {
        let d = UserDefaults.standard
        if d.object(forKey: "hk.keyCode") != nil {
            keyCode = UInt32(d.integer(forKey: "hk.keyCode"))
            modifiers = UInt32(d.integer(forKey: "hk.mods"))
            keyLabel = d.string(forKey: "hk.label") ?? "V"
        } else {
            keyCode = UInt32(kVK_ANSI_V)
            modifiers = UInt32(cmdKey | shiftKey)
            keyLabel = "V"
        }
        // Reset unsafe saved shortcuts (e.g. plain ⌘V would hijack paste everywhere)
        if !Prefs.isValid(keyCode: keyCode, modifiers: modifiers) {
            set(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(cmdKey | shiftKey), label: "V")
        }
    }

    private static let functionKeys: Set<UInt32> = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]

    /// A global shortcut is safe if it can't collide with everyday ⌘C/⌘V/⌘A style keys.
    static func isValid(keyCode: UInt32, modifiers: UInt32) -> Bool {
        if functionKeys.contains(keyCode) { return true }
        let cmd = modifiers & UInt32(cmdKey) != 0
        let shift = modifiers & UInt32(shiftKey) != 0
        let optOrCtrl = modifiers & UInt32(optionKey | controlKey) != 0
        return optOrCtrl || (cmd && shift)
    }

    func set(keyCode: UInt32, modifiers: UInt32, label: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = label
        let d = UserDefaults.standard
        d.set(Int(keyCode), forKey: "hk.keyCode")
        d.set(Int(modifiers), forKey: "hk.mods")
        d.set(label, forKey: "hk.label")
    }

    var parts: [String] {
        var p: [String] = []
        if modifiers & UInt32(controlKey) != 0 { p.append("⌃") }
        if modifiers & UInt32(optionKey) != 0 { p.append("⌥") }
        if modifiers & UInt32(shiftKey) != 0 { p.append("⇧") }
        if modifiers & UInt32(cmdKey) != 0 { p.append("⌘") }
        p.append(keyLabel)
        return p
    }

    var display: String { parts.joined() }

    static func carbonModifiers(from f: NSEvent.ModifierFlags) -> UInt32 {
        var m: UInt32 = 0
        if f.contains(.command) { m |= UInt32(cmdKey) }
        if f.contains(.shift) { m |= UInt32(shiftKey) }
        if f.contains(.option) { m |= UInt32(optionKey) }
        if f.contains(.control) { m |= UInt32(controlKey) }
        return m
    }

    static func label(for event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default: return (event.charactersIgnoringModifiers ?? "?").uppercased()
        }
    }
}
