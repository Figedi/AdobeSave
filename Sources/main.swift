import AppKit
import ServiceManagement
import Sparkle

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, SPUStandardUserDriverDelegate {
    private lazy var updates = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
    private var availableUpdate: String?
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        availableUpdate = update.displayVersionString
    }

    func standardUserDriverWillFinishUpdateSession() {
        availableUpdate = nil
    }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let settingsModel = SettingsModel()
    private var settingsWindow: SettingsWindowController?
    private var editors: [Editor] = []
    private var clocks: [pid_t: Reminder] = [:]
    private var modes: [pid_t: String] = [:]
    private var scanning = false
    private var keyMonitor: Any?
    private var banner: NSPanel?
    private var playback: Timer?
    #if DEVELOPMENT
    private var testing = false
    #else
    private let testing = false
    #endif
    private var gestures = SaveGesture.Kind.allCases.shuffled()
    private var messages = SaveLine.lines.shuffled()
    private var loginError: String?
    private var automation: Bool {
        get { UserDefaults.standard.bool(forKey: "automation") }
        set { UserDefaults.standard.set(newValue, forKey: "automation") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = updates
        menu.delegate = self
        item.menu = menu
        refresh()
        Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            self?.refresh()
            if self?.settingsWindow?.window?.isVisible == true { self?.refreshSettings() }
        }
    }

    private func refresh() {
        editors = AdobeMonitor.running().filter { AdobeMonitor.isWatched($0.bundleID) }
        let pids = Set(editors.map(\.pid))
        clocks = clocks.filter { pids.contains($0.key) }
        modes = modes.filter { pids.contains($0.key) }
        updateIcon()
        updateKeyMonitor()
        guard !scanning, !editors.isEmpty else { return }
        scanning = true
        DispatchQueue.global(qos: .utility).async { [editors, automation] in
            let readings = editors.map { editor -> (Editor, [String: Bool]?, String) in
                if automation, Automation.supports(editor), let docs = Automation.documents(editor) {
                    return (editor, docs, "Documents · \(docs.count) open")
                }
                let docs = AdobeMonitor.documents(editor)
                return (editor, docs, docs == nil ? "Timer only" : "Visible windows")
            }
            DispatchQueue.main.async {
                let now = Date()
                var alerts: [Int] = []
                for (editor, docs, mode) in readings where self.editors.contains(where: { $0.pid == editor.pid }) {
                    let pid = editor.pid
                    #if DEVELOPMENT
                    if self.modes[pid] == nil, CommandLine.arguments.contains("--diagnostics") {
                        let status = "\(editor.name) · \(mode) · \(docs.map { String($0.values.filter { $0 }.count) } ?? "unknown") unsaved\n"
                        FileHandle.standardOutput.write(Data(status.utf8))
                    }
                    #endif
                    self.modes[pid] = mode
                    self.clocks[pid, default: Reminder()].observe(docs, at: now)
                    if let level = self.clocks[pid]?.due(at: now) {
                        alerts.append(level)
                    }
                }
                if let level = alerts.max(), let stage = Stage(rawValue: level) {
                    self.show(stage)
                }
                self.scanning = false
                self.updateIcon()
                self.updateKeyMonitor()
            }
        }
    }

    private func updateKeyMonitor() {
        let needed = AXIsProcessTrusted() && (!editors.isEmpty || testing)
        if !needed, let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        } else if needed && keyMonitor == nil {
            keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, !event.isARepeat,
                      event.modifierFlags.intersection([.command, .shift, .control, .option]) == .command,
                      event.charactersIgnoringModifiers?.lowercased() == "s",
                      let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return }
                self.savePressed(in: pid)
            }
        }
    }

    private func savePressed(in pid: pid_t) {
        let inEditor = editors.contains { $0.pid == pid }
        guard inEditor || testing else { return }
        if inEditor { clocks[pid]?.acknowledge(at: Date()) }
        animateSave()
    }

    #if DEVELOPMENT
    @objc
    #endif
    private func animateSave() {
        let blob = banner?.contentView as? Blob
        guard blob?.saveElapsed == nil else { return }
        playback?.invalidate()
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let start = ProcessInfo.processInfo.systemUptime
        if let blob {
            if gestures.isEmpty { gestures = SaveGesture.Kind.allCases.shuffled() }
            blob.gesture = SaveGesture(kind: gestures.removeLast())
            blob.saveElapsed = 0
        }
        let duration = blob.map { reduced ? 1.5 : $0.stage.reactionDuration } ?? (reduced ? 0.8 : 1.25)
        let timer = Timer(timeInterval: reduced ? duration : 1 / 60, repeats: true) { [weak self] _ in
            guard let self else { return }
            let t = ProcessInfo.processInfo.systemUptime - start
            if t >= duration {
                self.clearBanner()
                self.updateIcon()
                return
            }
            if let blob {
                blob.saveElapsed = t
                blob.needsDisplay = true
            } else {
                self.item.button?.image = statusFeedbackGlyph(elapsed: t, reduced: reduced)
            }
        }
        playback = timer
        timer.fireDate = Date()
        RunLoop.main.add(timer, forMode: .common)
    }

    private func updateIcon() {
        let level = clocks.values.map { $0.stage(at: Date()) }.max() ?? 0
        if level == 0, let blob = banner?.contentView as? Blob, blob.saveElapsed == nil, !testing {
            clearBanner()
        }
        if playback == nil {
            item.button?.image = statusGlyph(stage: level >= 30 ? Stage(rawValue: level) : nil)
        }
        item.button?.toolTip = editors.isEmpty ? "AdobeSave · Waiting for Adobe apps" : "AdobeSave · \(editors.map(\.name).joined(separator: ", "))"
    }

    private func clearBanner() {
        playback?.invalidate()
        playback = nil
        banner?.orderOut(nil)
        banner = nil
        #if DEVELOPMENT
        testing = false
        #endif
        updateKeyMonitor()
    }

    private func show(_ stage: Stage, preview: Bool = false) {
        clearBanner()
        updateIcon()
        guard let button = item.button, let window = button.window, let screen = window.screen else { return }
        let buttonFrame = window.convertToScreen(button.convert(button.bounds, to: nil))
        let top = screen.frame.maxY
        let menuHeight = max(0, top - buttonFrame.minY)
        let width: CGFloat = stage == .flare ? 238 : 140
        let height: CGFloat = stage == .flare ? 175 : 120
        let x = min(screen.frame.maxX - width, max(screen.frame.minX, buttonFrame.midX - width / 2))
        let rect = CGRect(x: x, y: top - menuHeight - height, width: width, height: menuHeight + height)
        let panel = MascotPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.ignoresMouseEvents = true
        if messages.isEmpty { messages = SaveLine.lines.shuffled() }
        let line = stage == .flare ? SaveLine(messages.removeLast()) : nil
        let blob = Blob(size: rect.size, anchor: buttonFrame.midX - x, stage: stage, menuHeight: menuHeight, line: line)
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        blob.reduced = reduced
        panel.contentView = blob
        panel.orderFrontRegardless()
        banner = panel
        #if DEVELOPMENT
        testing = preview
        #endif
        updateKeyMonitor()
        let start = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: reduced ? stage.duration : 1 / 60, repeats: !reduced) { [weak self] _ in
            guard let self else { return }
            let t = ProcessInfo.processInfo.systemUptime - start
            if reduced || t >= stage.duration {
                self.clearBanner()
                self.updateIcon()
                return
            }
            let mouse = NSEvent.mouseLocation
            let local = CGPoint(x: mouse.x - rect.minX, y: rect.maxY - mouse.y)
            blob.follow(local, at: t)
        }
        if reduced { timer.fireDate = Date(timeIntervalSinceNow: stage.duration) }
        playback = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector? = nil) -> NSMenuItem {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            entry.target = self
            return entry
        }
        _ = add("AdobeSave   ·   ⌘S")
        if editors.isEmpty { _ = add("Waiting for Adobe apps") }
        for editor in editors {
            let clock = clocks[editor.pid] ?? Reminder()
            menu.addItem(.separator())
            _ = add(editor.name)
            let mode = modes[editor.pid] ?? "Checking…"
            let elapsed = "\(clock.minutes(at: Date())) min"
            if clock.fallback != nil {
                _ = add("Timer only · \(elapsed)")
                add("I saved — reset timer", #selector(resetTimer)).tag = Int(editor.pid)
            } else {
                let state = clock.changes.isEmpty ? "No changes detected" : "\(clock.changes.count) unsaved · \(elapsed)"
                _ = add("\(mode) · \(state)")
            }
        }
        menu.addItem(.separator())
        _ = add("Remind after 10, 20, 30 and 60 min")
        add("Settings…", #selector(showSettings)).keyEquivalent = ","
        #if DEVELOPMENT
        let admin = NSMenu(title: "Admin")
        add("Admin").submenu = admin
        for stage in Stage.allCases {
            let test = admin.addItem(withTitle: "Test \(stage.rawValue) min · \(stage.title)", action: #selector(preview), keyEquivalent: "")
            test.target = self
            test.tag = stage.rawValue
            if banner != nil && !testing { test.action = nil }
        }
        admin.addItem(.separator())
        if banner == nil || testing {
            admin.addItem(withTitle: "Simulate ⌘S", action: #selector(animateSave), keyEquivalent: "").target = self
        }
        if testing {
            admin.addItem(withTitle: "Stop preview", action: #selector(stopPreview), keyEquivalent: "").target = self
        }
        #endif
        menu.addItem(.separator())
        let updateTitle = availableUpdate.map { "Update to AdobeSave \($0)…" } ?? "Check for Updates…"
        add(updateTitle, #selector(SPUStandardUpdaterController.checkForUpdates(_:))).target = updates
        add("Quit AdobeSave", #selector(quit)).keyEquivalent = "q"
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            settingsModel.refresh = { [weak self] in
                if self?.settingsWindow?.window?.isVisible == true { self?.refreshSettings() }
            }
            settingsModel.setWatched = { [weak self] id, watched in
                UserDefaults.standard.set(watched, forKey: "watch.\(id)")
                self?.refresh()
                self?.refreshSettings()
            }
            settingsModel.toggleUpdates = { [weak self] in self?.toggleUpdates(); self?.refreshSettings() }
            settingsModel.toggleLogin = { [weak self] in self?.toggleLogin(); self?.refreshSettings() }
            settingsModel.toggleAutomation = { [weak self] in self?.toggleAutomation(); self?.refreshSettings() }
            settingsModel.openAccessibility = { [weak self] in self?.accessibility() }
            settingsWindow = SettingsWindowController(model: settingsModel)
        }
        refreshSettings()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.showWindow(nil)
        settingsWindow?.window?.makeKeyAndOrderFront(nil)
    }

    private func refreshSettings() {
        settingsModel.apps = AdobeMonitor.availableApps().map {
            SettingsModel.App(id: $0.id, name: $0.name, watched: AdobeMonitor.isWatched($0.id))
        }
        settingsModel.automaticUpdates = updates.updater.automaticallyChecksForUpdates
        settingsModel.startsAtLogin = SMAppService.mainApp.status == .enabled
        settingsModel.loginNeedsApproval = SMAppService.mainApp.status == .requiresApproval
        settingsModel.loginError = loginError
        settingsModel.automation = automation
        settingsModel.accessibilityEnabled = AXIsProcessTrusted()
    }

    @objc private func resetTimer(_ sender: NSMenuItem) {
        clocks[pid_t(sender.tag)]?.acknowledge(at: Date())
        updateIcon()
    }
    #if DEVELOPMENT
    @objc private func preview(_ sender: NSMenuItem) {
        guard let stage = Stage(rawValue: sender.tag), banner == nil || testing else { return }
        show(stage, preview: true)
    }
    @objc private func stopPreview() { if testing { clearBanner(); updateIcon() } }
    #endif
    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        loginError = nil
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try service.register()
            }
        } catch { loginError = error.localizedDescription }
    }
    @objc private func toggleUpdates() { updates.updater.automaticallyChecksForUpdates.toggle() }
    @objc private func toggleAutomation() { automation.toggle(); refresh() }
    @objc private func accessibility() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
