import Foundation

enum Automation {
    static func supports(_ editor: Editor) -> Bool {
        ["com.adobe.acrobat.pro", "com.adobe.photoshop", "com.adobe.illustrator", "com.adobe.indesign"].contains(editor.bundleID.lowercased())
    }

    static let script = """
        function run(args) {
            const app = Application(args[0]);
            if (!app.running()) return "";
            const bundle = args[0].toLowerCase();
            const acrobat = bundle === "com.adobe.acrobat.pro";
            const docs = app.documents;
            const result = Object.create(null);
            for (let i = 0; i < docs.length; i++) {
                const doc = docs[i];
                let dirty;
                try { dirty = doc.modified(); } catch (_) {}
                if (typeof dirty !== "boolean" && !acrobat && bundle !== "com.adobe.indesign") {
                    const saved = doc.saved();
                    if (typeof saved === "boolean") dirty = !saved;
                }
                if (typeof dirty !== "boolean") return "";
                let id;
                if (acrobat) {
                    try { id = doc.fileAlias()?.toString(); } catch (_) {}
                } else {
                    try { id = doc.id(); } catch (_) {}
                }
                const key = id == null ? doc.name() : String(id);
                result[key] = dirty || result[key] === true;
            }
            return JSON.stringify(result);
        }
        """

    // Ask the editor's scripting dictionary for every tab, without activating it.
    static func documents(_ editor: Editor) -> [String: Bool]? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-l", "JavaScript", "-e", script, editor.bundleID]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        DispatchQueue.global().asyncAfter(deadline: .now() + 30) {
            if process.isRunning { process.terminate() }
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return try? JSONDecoder().decode([String: Bool].self, from: data)
    }
}
