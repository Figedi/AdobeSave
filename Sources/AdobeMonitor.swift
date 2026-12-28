import AppKit
import ApplicationServices

struct Editor {
    let pid: pid_t
    let name: String
    let bundleID: String
}

enum AdobeMonitor {
    static func isCandidate(bundleID: String, name: String) -> Bool {
        guard bundleID.lowercased().hasPrefix("com.adobe.") else { return false }
        let description = "\(bundleID) \(name)".lowercased()
        let exclusions = ["lightroom", "helper", "utility", "utilities",
                      "creative cloud", "creativecloud", "installer", "uninstaller",
                      "crash", "notification", "ipc", "coresync", "desktopservice"]
        return !exclusions.contains(where: description.contains)
    }

    static func isWatched(_ bundleID: String, defaults: UserDefaults = .standard) -> Bool {
        let id = bundleID.lowercased()
        return defaults.object(forKey: "watch.\(id)") as? Bool
            ?? !(id.contains("acrobat") || id.contains("reader"))
    }

    static func availableApps() -> [(id: String, name: String)] {
        var apps: [String: String] = [:]
        for app in running() { apps[app.bundleID.lowercased()] = app.name }
        let files = FileManager.default
        for root in files.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask]) {
            guard let entries = files.enumerator(at: root, includingPropertiesForKeys: nil,
                                                 options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            for case let url as URL in entries where url.pathExtension == "app" {
                guard let id = Bundle(url: url)?.bundleIdentifier?.lowercased() else { continue }
                let name = url.deletingPathExtension().lastPathComponent
                if isCandidate(bundleID: id, name: name) { apps[id] = name }
            }
        }
        return apps.map { (id: $0.key, name: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func running() -> [Editor] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular,
                  let bundleID = app.bundleIdentifier,
                  let name = app.localizedName else { return nil }
            guard isCandidate(bundleID: bundleID, name: name) else { return nil }
            return Editor(pid: app.processIdentifier, name: name, bundleID: bundleID)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func documents(_ editor: Editor) -> [String: Bool]? {
        // Checking trust never displays the Accessibility permission prompt.
        guard AXIsProcessTrusted() else { return nil }
        let application = AXUIElementCreateApplication(editor.pid)
        var rawWindows: CFTypeRef?
        guard AXUIElementCopyAttributeValue(application, kAXWindowsAttribute as CFString,
                                            &rawWindows) == .success,
              let windows = rawWindows as? [AXUIElement] else { return nil }

        var documents: [String: Bool] = [:]
        for window in windows {
            var rawDocument: CFTypeRef?
            let documentResult = AXUIElementCopyAttributeValue(
                window, kAXDocumentAttribute as CFString, &rawDocument)
            var rawEdited: CFTypeRef?
            let editedResult = AXUIElementCopyAttributeValue(
                window, kAXEditedAttribute as CFString, &rawEdited)
            guard editedResult == .success, let edited = rawEdited as? Bool else {
                // A document window without an edited state cannot be declared clean.
                if documentResult == .success { return nil }
                if editedResult != .attributeUnsupported && editedResult != .noValue {
                    return nil
                }
                continue
            }

            var rawTitle: CFTypeRef?
            _ = AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &rawTitle)
            var rawIdentifier: CFTypeRef?
            _ = AXUIElementCopyAttributeValue(window, kAXIdentifierAttribute as CFString,
                                              &rawIdentifier)
            let identifier = (rawDocument as? String).flatMap { $0.isEmpty ? nil : $0 }
                ?? (rawIdentifier as? String).flatMap { $0.isEmpty ? nil : $0 }
                ?? (rawTitle as? String).flatMap { $0.isEmpty ? nil : $0 }
            guard let identifier else { return nil }
            // Multiple views of one document must preserve any dirty indication.
            documents[identifier] = (documents[identifier] ?? false) || edited
        }
        // With only unrecognized windows, AX has not established document support.
        return documents.isEmpty && !windows.isEmpty ? nil : documents
    }
}
