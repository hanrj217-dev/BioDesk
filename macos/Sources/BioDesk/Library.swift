import Foundation

final class Library {
    let root: URL
    let fm = FileManager.default
    var issuesURL: URL { root.appendingPathComponent("issues") }
    var chatsURL: URL { root.appendingPathComponent("conversations") }
    var runsURL: URL { root.appendingPathComponent("runs") }
    let encoder: JSONEncoder = { let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]; e.dateEncodingStrategy = .iso8601; return e }()
    let decoder: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }()

    init(root: URL) throws {
        self.root = root
        for dir in [root, issuesURL, chatsURL, runsURL] { try fm.createDirectory(at: dir, withIntermediateDirectories: true) }
    }
    func save<T: Encodable>(_ value: T, to url: URL) throws { try encoder.encode(value).write(to: url, options: .atomic) }
    func load() throws -> [Digest] {
        let urls = try fm.contentsOfDirectory(at: issuesURL, includingPropertiesForKeys: nil).filter { $0.pathExtension == "json" }
        // Surface corrupt files instead of silently dropping an archived issue.
        return try urls.map { u in
            do { return try decoder.decode(Digest.self, from: Data(contentsOf: u)) }
            catch { throw BioError.message("Could not read \(u.lastPathComponent): \(error.localizedDescription). Your files have been preserved.") }
        }.sorted { $0.date > $1.date }
    }
    func add(_ digest: Digest) throws {
        try digest.validate()
        let url = issuesURL.appendingPathComponent(digest.date + ".json")
        guard !fm.fileExists(atPath: url.path) else { throw BioError.message("An issue for \(digest.date) already exists; it was not overwritten.") }
        try save(digest, to: url)
        // JSON is the source of truth. Markdown export is an explicit reader action.
    }
    private func translationURL(for digest: Digest, language: SummaryLanguage) throws -> URL {
        let sourceID = stableID(String(decoding: try encoder.encode(digest), as: UTF8.self))
        return root.appendingPathComponent("translations").appendingPathComponent("\(sourceID)-\(language.rawValue).json")
    }
    func translation(for digest: Digest, language: SummaryLanguage) throws -> Digest? {
        let url = try translationURL(for: digest, language: language)
        guard fm.fileExists(atPath: url.path) else { return nil }
        return try decoder.decode(DigestTranslation.self, from: Data(contentsOf: url)).applying(to: digest, language: language)
    }
    func saveTranslation(_ translation: DigestTranslation, for digest: Digest, language: SummaryLanguage) throws -> Digest {
        let translated = try translation.applying(to: digest, language: language)
        let url = try translationURL(for: digest, language: language)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try save(translation, to: url)
        return translated
    }
    func messages(for paperID: String) throws -> [ChatMessage] {
        let path = chatsURL.appendingPathComponent(stableID(paperID) + ".json")
        guard fm.fileExists(atPath: path.path) else { return [] }
        return try decoder.decode([ChatMessage].self, from: Data(contentsOf: path))
    }
    func saveMessages(_ messages: [ChatMessage], for paperID: String) throws { try save(messages, to: chatsURL.appendingPathComponent(stableID(paperID) + ".json")) }
    func readState() throws -> ReaderState {
        let url = root.appendingPathComponent("reader-state.json")
        return fm.fileExists(atPath: url.path) ? try decoder.decode(ReaderState.self, from: Data(contentsOf: url)) : ReaderState()
    }
    func saveState(_ state: ReaderState) throws { try save(state, to: root.appendingPathComponent("reader-state.json")) }
    func researchInterests() throws -> ResearchInterests {
        let url = root.appendingPathComponent("research-interests.json")
        return fm.fileExists(atPath: url.path) ? try decoder.decode(ResearchInterests.self, from: Data(contentsOf: url)) : ResearchInterests()
    }
    func saveResearchInterests(_ interests: ResearchInterests) throws {
        try save(interests, to: root.appendingPathComponent("research-interests.json"))
    }
    func digestStyle() throws -> DigestStyle {
        let url = root.appendingPathComponent("digest-style.json")
        return fm.fileExists(atPath: url.path) ? try decoder.decode(DigestStyle.self, from: Data(contentsOf: url)) : DigestStyle()
    }
    func saveDigestStyle(_ style: DigestStyle) throws {
        try save(style, to: root.appendingPathComponent("digest-style.json"))
    }
    func readingExperience() throws -> ReadingExperience {
        let url = root.appendingPathComponent("reading-experience.json")
        guard fm.fileExists(atPath: url.path) else { return ReadingExperience() }
        let experience = try decoder.decode(ReadingExperience.self, from: Data(contentsOf: url))
        guard experience.version == 1 else { throw BioError.message("The reading preferences use an unsupported version.") }
        return experience
    }
    func saveReadingExperience(_ experience: ReadingExperience) throws {
        try save(experience, to: root.appendingPathComponent("reading-experience.json"))
    }
    func importDigest(from data: Data) throws -> Digest {
        var digest = try decoder.decode(Digest.self, from: data)
        digest.imported = true
        try add(digest)
        return digest
    }
    func historical() throws -> [CoveredPaper] {
        let u = root.appendingPathComponent("historical-papers.json")
        return fm.fileExists(atPath: u.path) ? try decoder.decode([CoveredPaper].self, from: Data(contentsOf: u)) : []
    }
    func covered(_ issues: [Digest]) throws -> Set<String> { Set(issues.flatMap { $0.papers.map(\.id) } + (try historical()).map(\.id)) }
    func ledger(_ issues: [Digest]) throws -> String {
        let records = issues.flatMap { d in d.papers.map { "\(d.date) | \($0.title) | DOI: \($0.doi) | \($0.url)" } }
        let ids = Set(issues.flatMap { $0.papers.map(\.id) })
        let prior = try historical().filter { !ids.contains($0.id) }.map { "Earlier digest or discussion | \($0.title) | DOI: \($0.doi) | \($0.url)" }
        return (records + prior).joined(separator: "\n")
    }
}
