import SwiftUI
import AppKit
import ServiceManagement
import UniformTypeIdentifiers

@MainActor final class AppModel: ObservableObject {
    @Published var issues: [Digest] = []
    @Published var selectedDate: String?
    @Published var selectedPaperID: String?
    @Published var state = ReaderState()
    @Published var messages: [ChatMessage] = []
    @Published var busy = false
    @Published var status = "Your research, kept in one place."
    @Published var error: ErrorReport?
    @Published var jargonResult: JargonEntry?
    @Published var search = ""
    @Published var filter = "All issues"
    @Published private(set) var researchInterests = ResearchInterests()
    @Published private(set) var filterByInterests = false
    @Published var showResearchInterests = false
    @Published var showChat = true
    @Published var showSidebar: Bool = UserDefaults.standard.object(forKey: "showSidebar") as? Bool ?? true
    @Published var showSettings = false
    @Published private(set) var readerZoom: Double = 1
    @Published private(set) var readingExperience = ReadingExperience()
    func setReaderZoom(_ value: Double) { readerZoom = ReaderZoom.clamped(value) }
    @Published private(set) var digestStyle = DigestStyle()
    @Published private(set) var styleMessage = ""
    @Published private(set) var proposingStyle = false
    @Published var codexConnectionStatus = "Checking Codex connection…"
    @Published var checkingCodex = false
    private var connection = CodexConnection()
    func loadDigestStyle() {
        guard !proposingStyle, let library else { return }
        do {
            digestStyle = try library.digestStyle()
            styleMessage = ""
        } catch { styleMessage = ErrorReport.from(error).summary(in: summaryLanguage) }
    }

    func proposeDigestStyle(_ advice: String) async -> Bool {
        guard !busy, !checkingCodex, let library else { return false }
        let text = advice.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= DigestStyle.textLimit else { return false }
        guard CodexRunner.executable() != nil else {
            styleMessage = "Connect Codex in Settings before sending a style request."
            return false
        }
        busy = true
        proposingStyle = true
        styleMessage = ""
        defer { proposingStyle = false; busy = false }
        do {
            var style = try library.digestStyle()
            let store = WorkflowStore(library: library, defaultURL: Resources.directory.appendingPathComponent("digest-instructions.txt"))
            let prompt = try style.conversationPrompt(workflow: store.load(), advice: text)
            let schema = try Resources.materialized("digest-style-schema.json", library: library)
            let answer = try await runner.codex.run(prompt: prompt, library: library, model: codexModel, schema: schema, seconds: 120, webSearch: false)
            let suggestion = try DigestStyle.Suggestion.decode(answer.text)
            style.record(advice: text, suggestion: suggestion)
            try library.saveDigestStyle(style)
            digestStyle = style
            return true
        } catch {
            styleMessage = ErrorReport.from(error).summary(in: summaryLanguage)
            return false
        }
    }

    func applyDigestStyle() {
        guard !busy, let library else { return }
        do {
            var style = try library.digestStyle()
            guard style.pending != nil else { return }
            style.apply()
            try library.saveDigestStyle(style)
            digestStyle = style
            styleMessage = "Style applied to future digests."
        } catch { styleMessage = ErrorReport.from(error).summary(in: summaryLanguage) }
    }

    func resetDigestStyle() {
        guard !busy, let library else { return }
        do {
            let fresh = DigestStyle()
            try library.saveDigestStyle(fresh)
            digestStyle = fresh
            styleMessage = "Style conversation reset."
        } catch { styleMessage = ErrorReport.from(error).summary(in: summaryLanguage) }
    }
    func checkCodexConnection(login: Bool = false, readyCheck: Bool = false) async {
        guard !checkingCodex else { return }
        checkingCodex = true
        codexConnectionStatus = login ? "Waiting for Codex sign-in…" : "Checking Codex connection…"
        defer { checkingCodex = false }
        do {
            let code = try await connection.run(login: login)
            guard code == 0 else {
                codexConnectionStatus = CodexConnection.summary(exitStatus: code)
                return
            }
            if readyCheck, !busy, let library {
                busy = true
                defer { busy = false }
                _ = try await runner.codex.run(prompt: "Reply with exactly: Connected. Do not use tools.", library: library,
                                               model: codexModel, seconds: 120, webSearch: false)
                codexConnectionStatus = "Connected to Codex and ready for Paperase runs"
            } else {
                codexConnectionStatus = CodexConnection.summary(exitStatus: code)
            }
        } catch { codexConnectionStatus = ErrorReport.from(error).summary(in: summaryLanguage) }
    }
    @Published var fontSize: Double = UserDefaults.standard.object(forKey: "fontSize") as? Double ?? 16
    @Published private(set) var summaryLanguage = SummaryLanguage(rawValue: UserDefaults.standard.string(forKey: "summaryLanguage") ?? "") ?? .english
    @Published private(set) var translatedIssue: Digest?
    @Published var showOriginalIssue = false
    @Published private(set) var translatingIssue = false
    func t(_ key: String) -> String { summaryLanguage.ui(key) }
    func t(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), locale: summaryLanguage.locale, arguments: arguments)
    }
    var localizedSchedule: String { digestSchedule.label(locale: summaryLanguage.locale, language: summaryLanguage) }
    @Published var automatic = UserDefaults.standard.object(forKey: "automatic") as? Bool ?? false
    @Published var scheduleHour: Int = UserDefaults.standard.object(forKey: "scheduleHour") as? Int ?? 9
    @Published var scheduleMinute: Int = UserDefaults.standard.object(forKey: "scheduleMinute") as? Int ?? 0
    @Published var scheduleWeekdays: Set<Int> = Set((UserDefaults.standard.array(forKey: "scheduleWeekdays") as? [Int]) ?? Array(1...7))
    var digestSchedule: DigestSchedule { DigestSchedule(hour: scheduleHour, minute: scheduleMinute, weekdays: scheduleWeekdays) }
    @Published var appearance = UserDefaults.standard.string(forKey: "appearance") ?? "System"
    var library: Library?
    let runner = EngineRouter()
    @Published var codexModel = UserDefaults.standard.string(forKey: "codexModel") ?? ""
    @Published var followUpEngine = FollowUpEngine.saved(UserDefaults.standard.string(forKey: "followUpEngine"))
    @Published var lmStudioHost = UserDefaults.standard.string(forKey: "lmStudioHost") ?? LMStudioRunner.defaultHost
    @Published var lmStudioModel = UserDefaults.standard.string(forKey: "lmStudioModel") ?? ""
    @Published var localModels: [String] = []
    @Published var loadingModels = false
    var canAsk: Bool { followUpEngine == .codex ? CodexRunner.executable() != nil : !lmStudioModel.isEmpty }
    var timer: Timer?
    var observers: [NSObjectProtocol] = []
    var retryAfter = Date.distantPast
    var selectedIssue: Digest? { issues.first { $0.date == selectedDate } }
    var readingIssue: Digest? { showOriginalIssue ? selectedIssue : translatedIssue ?? selectedIssue }
    var selectedPaper: Paper? { readingIssue?.papers.first { $0.id == selectedPaperID } ?? readingIssue?.papers.first }
    var visibleIssues: [Digest] {
        issues.filter { d in
            (search.isEmpty || d.markdown.localizedCaseInsensitiveContains(search) || d.papers.contains(where: { $0.field.localizedCaseInsensitiveContains(search) })) &&
            (filter != "Saved" || state.bookmarked.contains(d.id)) &&
            (filter != "Unread" || !state.read.contains(d.id)) &&
            (filter != "Imported digest" || d.isImported) &&
            (!filterByInterests || researchInterests.matches(d))
        }
    }
    init() {
        do {
            let root: URL
            if let override = ProcessInfo.processInfo.environment["BIODESK_LIBRARY"] { root = URL(fileURLWithPath: override) }
            else {
                // Keep the library location used by BioDesk so existing archives open after upgrading.
                root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("BioDesk")
            }
            let lib = try Library(root: root); library = lib
            state = try lib.readState()
            try refresh()
            researchInterests = try lib.researchInterests()
            readingExperience = try lib.readingExperience()
        } catch { self.error = ErrorReport.from(error) }
        // A fresh internal-test installation must not consume a daily attempt before
        // its owner has connected Codex. Existing users retain their saved setting.
        if ProcessInfo.processInfo.environment["BIODESK_LIBRARY"] == nil {
            let defaults = UserDefaults.standard
            if defaults.integer(forKey: "engineVersion") < 3 { defaults.set(3, forKey: "engineVersion") }
            // Old model names and endpoints belong to a different provider.
            defaults.set(followUpEngine.rawValue, forKey: "followUpEngine")
            defaults.removeObject(forKey: "ollamaHost")
            defaults.removeObject(forKey: "ollamaModel")
            if followUpEngine == .lmStudio { Task { await refreshModels() } }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in Task { @MainActor [weak self] in self?.checkSchedule() } }
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in Task { @MainActor [weak self] in self?.retryAfter = .distantPast; self?.checkSchedule() } })
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in Task { @MainActor [weak self] in self?.checkSchedule() } })
    }
    func refresh() throws {
        guard let library = library else { return }
        issues = try library.load()
        if selectedDate == nil { select(issues.first?.date, markAsRead: false) }
    }
    func setDefaultReadingMode(_ mode: PaperReadingMode) {
        updateReadingExperience { $0.defaultMode = mode }
    }
    func setReadingMode(_ mode: PaperReadingMode?, for paperID: String) {
        updateReadingExperience { $0.paperModes[paperID] = mode }
    }
    private func updateReadingExperience(_ update: (inout ReadingExperience) -> Void) {
        guard let library else { return }
        do {
            var next = try library.readingExperience()
            update(&next)
            try library.saveReadingExperience(next)
            readingExperience = next
        } catch { self.error = ErrorReport.from(error) }
    }
    func updateResearchInterests(_ interests: ResearchInterests) {
        guard let library else { return }
        do {
            try library.saveResearchInterests(interests)
            researchInterests = interests
            if !interests.isActive { filterByInterests = false }
            if filterByInterests || selectedDate == nil { keepVisibleSelection() }
        } catch {
            self.error = ErrorReport.classify("Could not save research interests. \(error.localizedDescription)")
        }
    }
    func setInterestFilter(_ enabled: Bool) {
        filterByInterests = enabled && researchInterests.isActive
        keepVisibleSelection()
    }
    private func keepVisibleSelection() {
        let visible = visibleIssues
        if !visible.contains(where: { $0.id == selectedDate }) {
            select(visible.first?.id, markAsRead: false)
        }
    }
    func select(_ date: String?, markAsRead: Bool = true) {
        guard date == nil || issues.contains(where: { $0.id == date }) else { return }
        selectedDate = date
        selectedPaperID = selectedIssue?.papers.first?.id
        loadTranslation()
        loadMessages()
        if markAsRead, let id = date, state.read.insert(id).inserted { persistState() }
    }
    func changeLanguage(_ language: SummaryLanguage) async {
        guard summaryLanguage != language, !busy, !checkingCodex else { return }
        summaryLanguage = language
        savePreferences()
        loadTranslation()
        status = translatedIssue == nil ? "Your research, kept in one place." : "Translation ready."
        await translateCurrentIssue()
    }
    private func loadTranslation() {
        showOriginalIssue = false
        translatedIssue = nil
        guard let source = selectedIssue, (source.language ?? .english) != summaryLanguage else { return }
        // A damaged cached translation can be regenerated from its original.
        translatedIssue = try? library?.translation(for: source, language: summaryLanguage)
    }
    func translateCurrentIssue() async {
        guard !busy, !checkingCodex, let library, let source = selectedIssue, translatedIssue == nil else { return }
        let language = summaryLanguage
        guard (source.language ?? .english) != language else { return }
        guard CodexRunner.executable() != nil else {
            status = "Connect Codex in Settings to translate this digest."
            return
        }
        busy = true
        translatingIssue = true
        error = nil
        status = "Translating the open digest with Codex…"
        defer { translatingIssue = false; busy = false }
        do {
            let prompt = try DigestTranslation.prompt(for: source, to: language, encoder: library.encoder)
            let schema = try Resources.materialized("digest-translation-schema.json", library: library)
            let response = try await runner.codex.run(prompt: prompt, library: library, model: codexModel,
                                                      schema: schema, seconds: 600, webSearch: false)
            let translation = try library.decoder.decode(DigestTranslation.self, from: Data(response.text.utf8))
            let digest = try library.saveTranslation(translation, for: source, language: language)
            if selectedIssue == source && summaryLanguage == language {
                translatedIssue = digest
                showOriginalIssue = false
            }
            status = "Translation ready."
        } catch {
            let report = ErrorReport.from(error)
            self.error = ErrorReport(code: "BD-TR-001", title: "Digest translation failed", message: report.message, workflow: [
                "Check the Codex connection in Settings.",
                "Open the issue and choose Translate digest to try again."
            ])
            status = "Translation failed. The original digest is still available."
        }
    }
    func selectPaper(_ id: String) { selectedPaperID = id; loadMessages() }
    func loadMessages() {
        do { messages = try selectedPaper.map { try library?.messages(for: $0.id) ?? [] } ?? [] }
        catch { self.error = ErrorReport.from(error); messages = [] }
    }
    func bookmark() {
        guard let id = selectedDate else { return }
        if state.bookmarked.contains(id) { state.bookmarked.remove(id) } else { state.bookmarked.insert(id) }
        persistState()
    }
    func markRead() {
        guard let id = selectedDate else { return }
        if state.read.contains(id) { state.read.remove(id) } else { state.read.insert(id) }
        persistState()
    }
    func isHighlighted(_ key: String) -> Bool { state.highlights.contains(key) }
    func toggleHighlight(_ key: String) {
        if state.highlights.contains(key) { state.highlights.remove(key) } else { state.highlights.insert(key) }
        persistState()
    }
    func highlightedSentences(in key: String) -> Set<String> { state.sentenceHighlights[key] ?? [] }
    func toggleSentenceHighlight(_ sentence: String, in key: String) {
        var sentences = state.sentenceHighlights[key] ?? []
        if sentences.contains(sentence) { sentences.remove(sentence) } else { sentences.insert(sentence) }
        if sentences.isEmpty { state.sentenceHighlights.removeValue(forKey: key) }
        else { state.sentenceHighlights[key] = sentences }
        persistState()
    }
    func toggleSidebar() {
        showSidebar.toggle()
        UserDefaults.standard.set(showSidebar, forKey: "showSidebar")
    }
    func persistState() { do { try library?.saveState(state) } catch { self.error = ErrorReport.from(error) } }
    func savePreferences() {
        let d = UserDefaults.standard; d.set(summaryLanguage.rawValue, forKey: "summaryLanguage"); d.set(fontSize, forKey: "fontSize"); d.set(automatic, forKey: "automatic"); d.set(showSidebar, forKey: "showSidebar"); d.set(scheduleHour, forKey: "scheduleHour"); d.set(scheduleMinute, forKey: "scheduleMinute"); d.set(scheduleWeekdays.sorted(), forKey: "scheduleWeekdays"); d.set(appearance, forKey: "appearance"); d.set(codexModel, forKey: "codexModel"); d.set(followUpEngine.rawValue, forKey: "followUpEngine"); d.set(lmStudioHost, forKey: "lmStudioHost"); d.set(lmStudioModel, forKey: "lmStudioModel")
    }
    func followUpEngineChanged() {
        savePreferences()
        if followUpEngine == .lmStudio { Task { await refreshModels() } }
    }
    func checkSchedule() {
        guard automatic, CodexRunner.executable() != nil, !busy, Date() >= retryAfter, digestSchedule.due(now: Date(), existing: Set(issues.map(\.date))) != nil else { return }
        guard UserDefaults.standard.string(forKey: "lastAutomaticAttempt") != Day.key() else { return }
        UserDefaults.standard.set(Day.key(), forKey: "lastAutomaticAttempt")
        Task { await generate() }
    }
    func generate() async {
        guard !busy, let library = library else { return }
        guard CodexRunner.executable() != nil else { showSettings = true; return }
        let today = Day.key()
        if issues.contains(where: { $0.date == today }) { select(today); status = "Today’s issue is already in your library."; return }
        let interests = researchInterests
        let language = summaryLanguage
        busy = true; error = nil; status = interests.isActive ? "Researching papers for your interests · checking original sources…" : "Researching today’s issue · checking original sources…"
        defer { busy = false }
        do {
            let prompt = try Resources.digestPrompt(date: today, library: library, issues: issues, interests: interests, language: language)
            let schema = try Resources.digestSchema(library: library)
            var result = try await runner.codex.run(prompt: prompt, library: library, model: codexModel, schema: schema)
            var responseFile = library.runsURL.appendingPathComponent("\(today)-\(UUID().uuidString).json")
            try Data(result.text.utf8).write(to: responseFile, options: .atomic)
            var digest = try Digest.decodeGenerated(from: Data(result.text.utf8), using: library.decoder)
            if DigestRecovery.needsAlternative(digest) {
                status = "First choices lacked complete text · finding an alternative paper…"
                let recoveryPrompt = try Resources.digestRecoveryPrompt(date: today, library: library, issues: issues, failedSelectionNote: digest.selectionNote, interests: interests, language: language)
                result = try await runner.codex.run(prompt: recoveryPrompt, library: library, model: codexModel, schema: schema)
                responseFile = library.runsURL.appendingPathComponent("\(today)-alternative-\(UUID().uuidString).json")
                try Data(result.text.utf8).write(to: responseFile, options: .atomic)
                digest = try Digest.decodeGenerated(from: Data(result.text.utf8), using: library.decoder)
            }
            if DigestRecovery.needsAlternative(digest) {
                if interests.isActive {
                    throw BioError.message("No fully verified main paper was found for your research interests. The search coverage is saved in your local Paperase library.")
                }
                throw BioError.message("Full-text verification was unavailable for this run. Paperase did not save an abstract-only issue. The detailed coverage note is saved with this run in your local Paperase library.")
            }
            if let failure = digest.generatedFormatFailure(language: language) {
                status = "Verified paper found · repairing the reading format and evidence depth…"
                let repairPrompt = try Resources.digestRepairPrompt(date: today, library: library, issues: issues, failedDigest: digest, failure: failure, interests: interests, language: language)
                result = try await runner.codex.run(prompt: repairPrompt, library: library, model: codexModel, schema: schema)
                responseFile = library.runsURL.appendingPathComponent("\(today)-repaired-\(UUID().uuidString).json")
                try Data(result.text.utf8).write(to: responseFile, options: .atomic)
                digest = try Digest.decodeGenerated(from: Data(result.text.utf8), using: library.decoder)
            }
            if let failure = digest.generatedFormatFailure(language: language) { throw BioError.message(failure) }
            try digest.validate(expectedDate: today, covered: library.covered(issues))
            try library.add(digest); try refresh()
            if filterByInterests && !researchInterests.matches(digest) {
                keepVisibleSelection()
                status = "Today’s issue is ready · clear the interest filter to view it"
            } else {
                select(today)
                status = "Today’s issue is ready · researched with Codex"
            }
        } catch { self.error = ErrorReport.from(error); status = "Generation needs attention. Your archive is safe."; retryAfter = Date().addingTimeInterval(3600) }
    }
    func jargon(for paper: Paper) -> [JargonEntry] {
        JargonGlossary.merged(generated: paper.jargon ?? [], saved: state.jargon[paper.id] ?? [])
    }
    func explainJargon(_ selection: String, paperID: String) async {
        let digest = readingIssue?.papers.contains(where: { $0.id == paperID }) == true ? readingIssue
            : issues.first { $0.papers.contains { $0.id == paperID } }
        guard let digest, let paper = digest.papers.first(where: { $0.id == paperID }),
              let term = JargonGlossary.term(selection) else { return }
        let key = JargonGlossary.lookupKey(term)
        if !key.isEmpty, let existing = jargon(for: paper).first(where: { JargonGlossary.lookupKey($0.term) == key }) {
            jargonResult = existing
            if !busy { status = "Definition already in the glossary." }
            return
        }
        if let definition = FieldGlossary.definition(for: term, in: paper.field, language: digest.language ?? .english) {
            jargonResult = definition
            return
        }
        guard !busy, let library else { return }
        guard canAsk else { showSettings = true; return }
        let language = summaryLanguage
        let engine = followUpEngine
        let prompt = JargonGlossary.prompt(paper: paper, selected: term, language: language, local: engine == .lmStudio)
        busy = true; error = nil; status = "Explaining selected jargon…"
        defer { busy = false }
        do {
            let result: APIResult
            if engine == .codex { result = try await runner.codex.run(prompt: prompt, library: library, model: codexModel, seconds: 120) }
            else { result = try await runner.lmStudio.run(prompt: prompt, host: lmStudioHost, model: lmStudioModel) }
            let explanation = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !explanation.isEmpty, explanation.count <= 2000 else { throw BioError.message("The jargon explanation was empty or too long.") }
            var next = state
            next.jargon[paper.id] = JargonGlossary.merged(generated: next.jargon[paper.id] ?? [], saved: [JargonEntry(term: term, explanation: explanation)])
            try library.saveState(next); state = next
            jargonResult = JargonEntry(term: term, explanation: explanation); status = "Jargon saved to this paper."
        } catch { self.error = ErrorReport.from(error); status = "Jargon explanation failed." }
    }
    func ask(_ question: String) async {
        guard !busy, let paper = selectedPaper, let library = library else { return }
        guard canAsk else { showSettings = true; return }
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        busy = true; error = nil; status = "Reading the paper and preparing your answer…"
        defer { busy = false }
        do {
            var history = try library.messages(for: paper.id)
            let engine = followUpEngine
            let prompt = ContextBuilder.followUp(paper: paper, messages: history, question: q, local: engine == .lmStudio, language: summaryLanguage)
            history.append(ChatMessage(role: "user", text: q)); try library.saveMessages(history, for: paper.id)
            if selectedPaper?.id == paper.id { messages = history }
            let answer: APIResult
            let provider: String
            if engine == .codex {
                provider = "Codex"; status = "Codex is preparing your answer…"
                answer = try await runner.codex.run(prompt: prompt, library: library, model: codexModel, seconds: 900)
            } else {
                provider = "LM Studio · \(lmStudioModel)"; status = t("%@ is reading the saved notes locally…", lmStudioModel)
                answer = try await runner.lmStudio.run(prompt: prompt, host: lmStudioHost, model: lmStudioModel)
            }
            history.append(ChatMessage(role: "assistant", text: answer.text, provider: provider)); try library.saveMessages(history, for: paper.id)
            if selectedPaper?.id == paper.id { messages = history }
            status = "Answer saved with this paper."
        } catch { self.error = ErrorReport.from(error); status = "Could not finish the answer. Your question is saved." }
    }
    func exportIssue() {
        guard let digest = readingIssue else { return }
        let panel = NSSavePanel(); panel.nameFieldStringValue = "Paperase-\(digest.date).md"; panel.allowedContentTypes = [.plainText]
        if panel.runModal() == .OK, let u = panel.url {
            do { try digest.markdown.write(to: u, atomically: true, encoding: .utf8) } catch { self.error = ErrorReport.from(error) }
        }
    }
    func importIssue() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.json]; panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK, let library = library else { return }
        var imported: [Digest] = []
        for url in panel.urls {
            do { imported.append(try library.importDigest(from: Data(contentsOf: url))) }
            catch { self.error = ErrorReport.from(error) }
        }
        guard let newest = imported.max(by: { $0.date < $1.date }) else { return }
        do {
            try refresh()
            filter = "Imported digest"
            search = ""
            filterByInterests = false
            select(newest.id, markAsRead: false)
            status = imported.count == 1 ? "Imported one digest." : t("Imported %d digests.", imported.count)
        } catch { self.error = ErrorReport.from(error) }
    }
    func testConnection() async {
        guard !busy, let library = library else { return }
        busy = true; defer { busy = false }
        error = nil
        do {
            if followUpEngine == .codex { _ = try await runner.codex.run(prompt: "Reply with exactly: Connected. Do not use tools.", library: library, model: codexModel, seconds: 120) }
            else { _ = try await runner.lmStudio.run(prompt: "Reply with exactly: Connected", host: lmStudioHost, model: lmStudioModel) }
            status = t("%@ connection verified.", followUpEngine.rawValue)
        } catch { self.error = ErrorReport.from(error) }
    }
    func refreshModels() async {
        guard !loadingModels else { return }; loadingModels = true; defer { loadingModels = false }
        let address = lmStudioHost
        do {
            let models = try await runner.lmStudio.models(host: address)
            guard address == lmStudioHost else { return }
            localModels = models
            if !models.contains(lmStudioModel) { lmStudioModel = models.first ?? "" }
            savePreferences()
            status = models.isEmpty ? "No chat models found. Download a model in LM Studio." : t("Found %d LM Studio chat model(s).", models.count)
            if self.error?.code == "BD-LM-001" { self.error = nil }
        } catch {
            guard address == lmStudioHost else { return }
            localModels = []
            self.error = ErrorReport.classify("Could not reach LM Studio. Start its local server and check the address. \(error.localizedDescription)")
        }
    }
    func chooseCodex() {
        let panel = NSOpenPanel(); panel.message = t("Choose the Codex executable"); panel.showsHiddenFiles = true
        if panel.runModal() == .OK, let u = panel.url, FileManager.default.isExecutableFile(atPath: u.path) { UserDefaults.standard.set(u.path, forKey: "codexPath"); objectWillChange.send() }
    }
}
