import AppKit
import Carbon.HIToolbox
import ServiceManagement

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    // NSApplication.delegate is weak.
    private static var instance: AppDelegate?

    private let store = ClipStore()
    private lazy var monitor = ClipboardMonitor(store: store)
    private lazy var strip = StripController(store: store)
    private var statusItem: NSStatusItem?
    private var hotKey: HotKey?
    private var showItem: NSMenuItem?
    private let recorder = ShortcutRecorder()
    // Private system sound, so it can vanish in an OS update; Tink is the public fallback.
    private let copySound = NSSound(contentsOfFile: "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/dock/poof item off dock.aif", byReference: true)
        ?? NSSound(named: "Tink")
    private var soundOn: Bool {
        get { UserDefaults.standard.object(forKey: "playCopySound") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "playCopySound") }
    }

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
        statusItem?.isVisible = !UserDefaults.standard.bool(forKey: "hideMenuBarIcon")
        // Start at login by default, but only for an installed copy, so `make run` builds don't register.
        if !UserDefaults.standard.bool(forKey: "configuredLoginItem"),
           Bundle.main.bundleURL.deletingLastPathComponent().path == "/Applications" {
            UserDefaults.standard.set(true, forKey: "configuredLoginItem")
            try? SMAppService.mainApp.register()
        }
        if !UserDefaults.standard.bool(forKey: "askedForAccessibility") {
            UserDefaults.standard.set(true, forKey: "askedForAccessibility")
            Paster.ensureAccessibility()
        }
        strip.onActivate = { [weak self] item in self?.paste(item) }
        strip.onCopy = { [weak self] item in
            self?.copy(item)
            self?.playCopySound()
        }
        monitor.onRecord = { [weak self] in self?.playCopySound() }
        let shortcut = Shortcut.saved
        if !register(shortcut) {
            showAlert("Pastey couldn't use \(shortcut.displayName)",
                      "macOS refused it, usually because something else uses it. Pick another with Change Shortcut… in the menu bar icon's menu.")
        }
    }

    @discardableResult
    private func register(_ shortcut: Shortcut) -> Bool {
        hotKey = nil
        hotKey = HotKey(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers) { [weak self] in
            MainActor.assumeIsolated { self?.strip.toggle() }
        }
        guard hotKey != nil else { return false }
        showItem?.keyEquivalent = shortcut.menuKey
        showItem?.keyEquivalentModifierMask = shortcut.menuModifiers
        return true
    }

    @objc private func changeShortcut() {
        let previous = Shortcut.saved
        // Unregister first, or pressing the current shortcut would open the strip instead of being recorded.
        hotKey = nil
        recorder.onFinish = { [weak self] shortcut in
            guard let self else { return }
            if let shortcut, self.register(shortcut) {
                Shortcut.saved = shortcut
                return
            }
            self.register(previous)
            if let shortcut {
                self.showAlert("Pastey couldn't use \(shortcut.displayName)", "macOS refused it, usually because something else uses it. Pastey kept \(previous.displayName).")
            }
        }
        recorder.show(current: previous)
    }

    private func showAlert(_ message: String, _ info: String) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = info
        alert.runModal()
    }

    // With the icon hidden, opening the app again (Finder, Spotlight, `open`) is the only way back to the menu.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        UserDefaults.standard.set(false, forKey: "hideMenuBarIcon")
        statusItem?.isVisible = true
        return false
    }

    @objc private func hideMenuBarIcon() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Hide the menu bar icon?"
        alert.informativeText = "\(Shortcut.saved.displayName) still opens your history. To get the icon back, open Pastey again from Applications or Spotlight."
        alert.addButton(withTitle: "Hide")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        UserDefaults.standard.set(true, forKey: "hideMenuBarIcon")
        statusItem?.isVisible = false
    }

    @objc private func showStrip() {
        strip.toggle()
    }

    @objc private func clearHistory() {
        // An accessory app's alert opens behind the frontmost app unless we activate first.
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Clear clipboard history?"
        alert.informativeText = "Every saved clip will be deleted. This can't be undone."
        alert.addButton(withTitle: "Clear").hasDestructiveAction = true
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { store.clear() }
    }

    @objc private func toggleSound(_ sender: NSMenuItem) {
        soundOn.toggle()
        sender.state = soundOn ? .on : .off
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        sender.state = service.status == .enabled ? .on : .off
    }

    // Login items can be switched off in System Settings, so re-read the status each time the menu opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.item(withTitle: "Open at Login")?.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    private func playCopySound() {
        guard soundOn, let copySound else { return }
        copySound.stop()
        copySound.play()
    }

    private func copy(_ item: ClipItem, then completion: (() -> Void)? = nil) {
        Paster.copy(item, store: store)
        monitor.skipCurrentChange()
        store.bump(item)
        strip.hide(then: completion)
    }

    private func paste(_ item: ClipItem) {
        // ⌘V sent while the strip is still key would land in the search field, so wait for it to close.
        copy(item) { [weak self] in
            // Without the grant the keystroke is silently dropped; the clip is still copied for a manual ⌘V.
            guard Paster.ensureAccessibility() else { return }
            self?.strip.previousApp?.activate()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                MainActor.assumeIsolated { Paster.sendPasteKeystroke() }
            }
        }
    }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Pastey")
        let menu = NSMenu()
        menu.delegate = self
        let show = NSMenuItem(title: "Show Pastey", action: #selector(showStrip), keyEquivalent: "")
        show.target = self
        menu.addItem(show)
        showItem = show
        let change = NSMenuItem(title: "Change Shortcut…", action: #selector(changeShortcut), keyEquivalent: "")
        change.target = self
        menu.addItem(change)
        let clear = NSMenuItem(title: "Clear History", action: #selector(clearHistory), keyEquivalent: "")
        clear.target = self
        menu.addItem(clear)
        let sound = NSMenuItem(title: "Play Sound on Copy", action: #selector(toggleSound), keyEquivalent: "")
        sound.target = self
        sound.state = soundOn ? .on : .off
        menu.addItem(sound)
        let login = NSMenuItem(title: "Open at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        login.target = self
        menu.addItem(login)
        let hide = NSMenuItem(title: "Hide Menu Bar Icon", action: #selector(hideMenuBarIcon), keyEquivalent: "")
        hide.target = self
        menu.addItem(hide)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Pastey", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        return item
    }
}
