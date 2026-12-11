import AppKit
import Carbon.HIToolbox

@MainActor
final class StripController {
    let model: StripModel
    /// App that was frontmost before the strip opened; the paste target.
    private(set) var previousApp: NSRunningApplication?
    var onActivate: ((ClipItem) -> Void)? {
        get { model.onActivate }
        set { model.onActivate = newValue }
    }
    var onCopy: ((ClipItem) -> Void)?

    private lazy var panel = StripPanel(rootView: StripView(model: model))
    private var isShown = false
    private var keyMonitor: Any?
    private var mouseMonitor: Any?
    private var resignObserver: NSObjectProtocol?

    private let height: CGFloat = 290
    private let margin: CGFloat = 12

    init(store: ClipStore) {
        model = StripModel(store: store)
    }

    func toggle() {
        isShown ? hide() : show()
    }

    func show() {
        guard !isShown else { return }
        isShown = true
        // After one of our alerts we are frontmost ourselves, which would make the paste go nowhere.
        if let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != getpid() { previousApp = front }
        model.reset()

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let target = NSRect(x: visible.minX + margin, y: visible.minY + margin,
                            width: visible.width - margin * 2, height: height)

        panel.setFrame(target.offsetBy(dx: 0, dy: -40), display: false)
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(target, display: true)
            panel.animator().alphaValue = 1
        }
        installMonitors()
    }

    /// `completion` runs once the panel is off screen and no longer key.
    func hide(then completion: (() -> Void)? = nil) {
        guard isShown else { completion?(); return }
        isShown = false
        removeMonitors()
        let target = panel.frame.offsetBy(dx: 0, dy: -40)
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(target, display: true)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                // A re-show during the fade-out must not be cancelled by this late orderOut.
                guard let self, !self.isShown else { return }
                self.panel.orderOut(nil)
                completion?()
            }
        })
    }

    private func installMonitors() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = Int(event.keyCode)
            let command = event.modifierFlags.contains(.command)
            return MainActor.assumeIsolated { self?.handleKey(keyCode, command: command) ?? false } ? nil : event
        }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.hide() }
        }
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.hide() }
        }
    }

    private func removeMonitors() {
        [keyMonitor, mouseMonitor].compactMap { $0 }.forEach(NSEvent.removeMonitor)
        keyMonitor = nil
        mouseMonitor = nil
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
    }

    /// Returns whether the key was consumed; anything unhandled falls through to the search field.
    private func handleKey(_ keyCode: Int, command: Bool) -> Bool {
        switch keyCode {
        case kVK_Delete where command && !searchHasSelection: model.deleteSelection()
        // An accessory app has no Edit menu, so the field never gets these key equivalents on its own.
        case kVK_ANSI_C where command && searchHasSelection: NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil)
        case kVK_ANSI_C where command: if let item = model.selectedItem { onCopy?(item) }
        case kVK_ANSI_X where command: NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: nil)
        case kVK_ANSI_V where command: NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil)
        case kVK_ANSI_A where command: NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
        case kVK_LeftArrow: model.moveSelection(by: -1)
        case kVK_RightArrow: model.moveSelection(by: 1)
        case kVK_Escape: hide()
        case kVK_Return, kVK_ANSI_KeypadEnter: model.activateSelection()
        default: return false
        }
        return true
    }

    private var searchHasSelection: Bool {
        (panel.firstResponder as? NSTextView).map { $0.selectedRange().length > 0 } ?? false
    }
}
