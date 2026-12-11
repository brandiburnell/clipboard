import AppKit
import Carbon.HIToolbox

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // NSApplication.delegate is weak.
    private static var instance: AppDelegate?

    private let store = ClipStore()
    private lazy var monitor = ClipboardMonitor(store: store)
    private lazy var strip = StripController(store: store)
    private var statusItem: NSStatusItem?
    private var hotKey: HotKey?

    static func main() {
        let app = NSApplication.shared
        instance = AppDelegate()
        app.delegate = instance
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor.start()
        statusItem = makeStatusItem()
        Paster.ensureAccessibility()
        strip.onActivate = { [weak self] item in self?.paste(item) }
        strip.onCopy = { [weak self] item in self?.copy(item) }
        hotKey = HotKey(keyCode: kVK_ANSI_V, modifiers: cmdKey | shiftKey) { [weak self] in
            MainActor.assumeIsolated { self?.strip.toggle() }
        }
    }

    @objc private func showStrip() {
        strip.toggle()
    }

    @objc private func clearHistory() {
        store.clear()
    }

    private func copy(_ item: ClipItem) {
        Paster.copy(item, store: store)
        monitor.skipCurrentChange()
        store.bump(item)
        strip.hide()
    }

    private func paste(_ item: ClipItem) {
        copy(item)
        strip.previousApp?.activate()
        // Give the target app a moment to become key again before it receives ⌘V.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            MainActor.assumeIsolated { Paster.sendPasteKeystroke() }
        }
    }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Clipboard")
        let menu = NSMenu()
        let show = NSMenuItem(title: "Show Clipboard", action: #selector(showStrip), keyEquivalent: "v")
        show.keyEquivalentModifierMask = [.command, .shift]
        show.target = self
        menu.addItem(show)
        let clear = NSMenuItem(title: "Clear History", action: #selector(clearHistory), keyEquivalent: "")
        clear.target = self
        menu.addItem(clear)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Clipboard", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        return item
    }
}
