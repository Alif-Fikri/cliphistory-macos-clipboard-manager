import AppKit
import SwiftUI
import Combine

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(size: NSSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var panel: FloatingPanel?
    private var settingsWindow: NSWindow?
    private let hotKey = HotKey()
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        ClipStore.shared.start()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "ClipHistory")
        rebuildMenu()

        hotKey.onPress = { [weak self] in
            MainActor.assumeIsolated { self?.togglePanel() }
        }
        registerHotKey()

        // Re-register + refresh menu when the shortcut changes
        Prefs.shared.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async { self?.registerHotKey(); self?.rebuildMenu() }
            }
            .store(in: &cancellables)

        if !UserDefaults.standard.bool(forKey: "didWelcome") {
            UserDefaults.standard.set(true, forKey: "didWelcome")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.openSettings() }
        }

        if !UserDefaults.standard.bool(forKey: "didPromptAX") {
            UserDefaults.standard.set(true, forKey: "didPromptAX")
            let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(opts)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel()
        return true
    }

    private func registerHotKey() {
        let p = Prefs.shared
        hotKey.register(keyCode: p.keyCode, modifiers: p.modifiers)
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        let show = NSMenuItem(title: "Show History   \(Prefs.shared.display)", action: #selector(showPanelAction), keyEquivalent: "")
        show.target = self
        menu.addItem(show)
        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    // MARK: - Panel

    @objc private func showPanelAction() { showPanel() }

    private func togglePanel() {
        if let p = panel, p.isVisible { closePanel() } else { showPanel() }
    }

    private func showPanel() {
        closePanel()
        let size = NSSize(width: 480, height: 540)
        let p = FloatingPanel(size: size)
        let view = PopupView(onChoose: { [weak self] item in self?.choose(item) },
                             onClose: { [weak self] in self?.closePanel() },
                             onSettings: { [weak self] in self?.closePanel(); self?.openSettings() })
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(origin: .zero, size: size)
        p.contentView = host

        // Center on the screen where the mouse is
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        if let f = screen?.visibleFrame {
            p.setFrameOrigin(NSPoint(x: f.midX - size.width / 2, y: f.midY - size.height / 2 + 60))
        }

        panel = p
        p.makeKeyAndOrderFront(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self, let cur = self.panel, cur === p else { return }
            NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: p, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.closePanel() }
            }
        }
    }

    private func closePanel() {
        guard let p = panel else { return }
        NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: p)
        p.orderOut(nil)
        panel = nil
    }

    private func choose(_ item: ClipItem) {
        ClipStore.shared.copyToPasteboard(item)
        closePanel()
        guard AXIsProcessTrusted() else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            let src = CGEventSource(stateID: .combinedSessionState)
            let down = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: true)   // V
            let up = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: false)
            down?.flags = .maskCommand
            up?.flags = .maskCommand
            down?.post(tap: .cghidEventTap)
            up?.post(tap: .cghidEventTap)
        }
    }

    // MARK: - Settings

    @objc private func openSettings() {
        if settingsWindow == nil {
            let view = SettingsView(onRecordingChanged: { [weak self] recording in
                // pause the global hotkey while recording so it doesn't fire
                if recording { self?.hotKey.unregister() } else { self?.registerHotKey() }
            })
            let w = NSWindow(contentViewController: NSHostingController(rootView: view))
            w.title = "Settings"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { [weak self] in self?.settingsWindow?.makeFirstResponder(nil) }
    }
}

@main
struct ClipHistoryApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = MainActor.assumeIsolated { AppDelegate() }
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
