import Foundation

struct WorkflowStore {
    let library: Library
    let defaultURL: URL
    var savedURL: URL { library.root.appendingPathComponent("digest-workflow.md") }

    func defaultText() throws -> String { try String(contentsOf: defaultURL, encoding: .utf8) }
    func load() throws -> String {
        let url = FileManager.default.fileExists(atPath: savedURL.path) ? savedURL : defaultURL
        return try String(contentsOf: url, encoding: .utf8)
    }
    func save(_ text: String) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw BioError.message("The digest workflow cannot be empty.")
        }
        try text.write(to: savedURL, atomically: true, encoding: .utf8)
    }
    func restoreDefault() throws -> String {
        let text = try defaultText()
        try save(text)
        return text
    }
}
