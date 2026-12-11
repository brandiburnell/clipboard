import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable, Equatable {
    var keyCode: Int
    /// Carbon modifier mask, as `RegisterEventHotKey` takes it.
    var modifiers: Int
    /// Lowercased character for `keyCode`, or "space".
    var key: String

    static let standard = Shortcut(keyCode: kVK_ANSI_V, modifiers: cmdKey | shiftKey, key: "v")

    static var saved: Shortcut {
        get {
            guard let data = UserDefaults.standard.data(forKey: "shortcut"),
                  let shortcut = try? JSONDecoder().decode(Shortcut.self, from: data) else { return .standard }
            return shortcut
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "shortcut") }
    }

    init(keyCode: Int, modifiers: Int, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }

    init?(event: NSEvent) {
        let flags = event.modifierFlags
        var modifiers = 0
        if flags.contains(.command) { modifiers |= cmdKey }
        if flags.contains(.option) { modifiers |= optionKey }
        if flags.contains(.control) { modifiers |= controlKey }
        if flags.contains(.shift) { modifiers |= shiftKey }
        // Plain ⌥ or ⇧ combos type characters, and plain ⌘ ones (⌘V, ⌘C…) belong to every app.
        guard modifiers & (cmdKey | controlKey) != 0, modifiers != cmdKey else { return nil }

        let key: String
        if Int(event.keyCode) == kVK_Space {
            key = "space"
        } else {
            // Arrows and function keys come through as private-use characters that can't be shown.
            guard let chars = event.charactersIgnoringModifiers?.lowercased(), chars.count == 1,
                  let scalar = chars.unicodeScalars.first, scalar.value >= 0x21, scalar.value != 0x7F, scalar.value < 0xF700 else { return nil }
            key = chars
        }
        self.init(keyCode: Int(event.keyCode), modifiers: modifiers, key: key)
    }

    var displayName: String {
        var name = ""
        if modifiers & controlKey != 0 { name += "⌃" }
        if modifiers & optionKey != 0 { name += "⌥" }
        if modifiers & shiftKey != 0 { name += "⇧" }
        if modifiers & cmdKey != 0 { name += "⌘" }
        return name + (key == "space" ? "Space" : key.uppercased())
    }

    var menuKey: String { key == "space" ? " " : key }

    var menuModifiers: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers & controlKey != 0 { flags.insert(.control) }
        if modifiers & optionKey != 0 { flags.insert(.option) }
        if modifiers & shiftKey != 0 { flags.insert(.shift) }
        if modifiers & cmdKey != 0 { flags.insert(.command) }
        return flags
    }
}

/// A small window that captures the next key combination as the new shortcut.
@MainActor
final class ShortcutRecorder: NSObject, NSWindowDelegate {
    /// Called once per `show`, with nil when the user cancels.
    var onFinish: ((Shortcut?) -> Void)?

    private lazy var window = makeWindow()
    private let current = NSTextField(labelWithString: "")
    private var monitor: Any?

    func show(current shortcut: Shortcut) {
        guard monitor == nil else { return window.makeKeyAndOrderFront(nil) }
        current.stringValue = shortcut.displayName
        NSApp.activate()
        window.center()
        window.makeKeyAndOrderFront(nil)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated { self?.record(event) }
            return nil
        }
    }

    func windowWillClose(_ notification: Notification) {
        finish(nil)
    }

    private func record(_ event: NSEvent) {
        if Int(event.keyCode) == kVK_Escape { return finish(nil) }
        guard let shortcut = Shortcut(event: event) else { return NSSound.beep() }
        finish(shortcut)
    }

    @objc private func reset() {
        finish(.standard)
    }

    private func finish(_ shortcut: Shortcut?) {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        window.orderOut(nil)
        onFinish?(shortcut)
    }

    private func makeWindow() -> NSWindow {
        let title = NSTextField(labelWithString: "Press a new shortcut to open Pastey")
        current.font = .systemFont(ofSize: 24, weight: .semibold)
        let hint = NSTextField(labelWithString: "Use ⌃, or ⌘ with ⇧, ⌥ or ⌃, plus a key. Esc cancels.")
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 11)
        let reset = NSButton(title: "Reset to \(Shortcut.standard.displayName)", target: self, action: #selector(reset))

        let stack = NSStackView(views: [title, current, hint, reset])
        stack.orientation = .vertical
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 30, bottom: 20, right: 30)

        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Pastey Shortcut"
        window.contentView = stack
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.delegate = self
        return window
    }
}
