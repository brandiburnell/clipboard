import AppKit
import Carbon.HIToolbox

@MainActor
enum Paster {
    static func copy(_ item: ClipItem, store: ClipStore) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        switch item.kind {
        case .text:
            pasteboard.setString(item.text ?? "", forType: .string)
        case .file:
            let urls = (item.text ?? "").split(separator: "\n").map { URL(fileURLWithPath: String($0)) as NSURL }
            pasteboard.writeObjects(urls)
        case .image:
            if let file = item.imageFile,
               let data = try? Data(contentsOf: store.imagesDir.appendingPathComponent(file)) {
                pasteboard.setData(data, forType: .png)
            }
        }
    }

    /// Synthesizing ⌘V into another app requires the Accessibility permission.
    static func sendPasteKeystroke() {
        let source = CGEventSource(stateID: .combinedSessionState)
        for keyDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: keyDown)
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }

    @discardableResult
    static func ensureAccessibility(prompt: Bool = true) -> Bool {
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary)
    }
}
