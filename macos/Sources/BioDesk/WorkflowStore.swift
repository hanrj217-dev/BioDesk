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
}
