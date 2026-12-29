import Foundation
import AppKit

@main struct SmokeTests {
    @MainActor static func main() async throws {
        var count = 0
        func check(_ condition: @autoclosure () -> Bool, _ name: String) {
            guard condition() else { fatalError("FAIL: \(name)") }; count += 1; print("PASS: \(name)")
        }
        func rejects(_ name: String, _ work: () throws -> Void) {
            do { try work(); fatalError("FAIL: \(name) did not throw") } catch { count += 1; print("PASS: \(name)") }
        }
        check(EnginePolicy.daily == .codex, "Daily engine is fixed to Codex")
        let args = CodexRunner.arguments(output: URL(fileURLWithPath: "/tmp/answer"), schema: nil, model: "model; echo nope")
        check(args.contains("read-only") && args.contains("--ephemeral") && args.contains("--ignore-user-config"), "Codex uses isolated read-only runs")
        check(args.contains("model; echo nope") && args.last == "-", "Arguments are not shell-interpolated")
        check(FollowUpEngine.saved("Ollama") == .lmStudio && FollowUpEngine.saved("Codex") == .codex && FollowUpEngine.saved("LM Studio") == .lmStudio, "Migrate the previous local preference to LM Studio")
        check(FollowUpEngine.allCases == [.codex, .lmStudio], "Only Codex and LM Studio remain selectable")
        let localURL = try LMStudioRunner.endpoint("http://127.0.0.1:1234/v1", path: "api/v1/chat")
        check(localURL.absoluteString == "http://127.0.0.1:1234/api/v1/chat", "LM Studio endpoint normalizes its optional base path")
        rejects("Remote LM Studio hosts refused") { _ = try LMStudioRunner.endpoint("https://example.com", path: "api/v1/chat") }
        rejects("Credentials in endpoint refused") { _ = try LMStudioRunner.endpoint("http://user@localhost:1234", path: "api/v1/chat") }
        rejects("Queries in endpoint refused") { _ = try LMStudioRunner.endpoint("http://localhost:1234?redirect=remote", path: "api/v1/chat") }
        let modelsData = Data(#"{"models":[{"key":"chat","type":"llm","format":"gguf","size_bytes":100,"max_context_length":32768},{"key":"embed","type":"embedding","format":"gguf","size_bytes":100},{"key":"unavailable","type":"llm","format":"gguf","size_bytes":0}]}"#.utf8)
        let modelKeys = try LMStudioRunner.modelKeys(modelsData, status: 200)
        check(modelKeys == ["chat"], "LM Studio discovers chat models and excludes embeddings")
        let localRequest = try LMStudioRunner.chatRequest(prompt: "Explain in Spanish, in one short sentence.", host: LMStudioRunner.defaultHost, model: "chat", contextLength: 8192)
        let localBody = try JSONSerialization.jsonObject(with: localRequest.httpBody!) as! [String: Any]
        check(localBody["store"] as? Bool == false && (localBody["integrations"] as? [String])?.isEmpty == true && localBody["context_length"] as? Int == 8192 && localBody["model"] as? String == "chat", "LM Studio requests disable stored sessions and remote integrations")
        let systemPrompt = localBody["system_prompt"] as? String ?? ""
        check(localBody["input"] as? String == "Explain in Spanish, in one short sentence." && systemPrompt.contains("Follow the answer language and output format") && !systemPrompt.contains("English") && !systemPrompt.contains("Chinese"), "LM Studio defers to the requested Spanish language and concise format")
        let localData = Data(#"{"output":[{"type":"reasoning","content":"Private reasoning"},{"type":"message","content":"Hello"}],"stats":{"input_tokens":5,"total_output_tokens":4}}"#.utf8)
        let localResult = try LMStudioRunner.parse(localData, status: 200)
        check(localResult.text == "Hello" && localResult.outputTokens == 4, "Local answer parsed")
        rejects("Incomplete local output refused") { _ = try LMStudioRunner.parse(Data(#"{"output":[]}"#.utf8), status: 200) }
        rejects("Output token limit refused") { _ = try LMStudioRunner.parse(Data(#"{"output":[{"type":"message","content":"Partial"}],"stats":{"total_output_tokens":3000}}"#.utf8), status: 200) }
        rejects("Unexpected tool calls refused") { _ = try LMStudioRunner.parse(Data(#"{"output":[{"type":"tool_call"},{"type":"message","content":"Hello"}],"stats":{"total_output_tokens":4}}"#.utf8), status: 200) }
        check(ErrorReport.classify("LM Studio connection failed").code == "BD-LM-001", "LM Studio has a dedicated recovery workflow")
        let blocks = ReadingLayout.blocks("**Evidence**\n\n- First\n  continued\n- Second\n\n---\n\nParagraph.")
        check(blocks.count == 5 && blocks[0].kind == "heading" && blocks[1].text == "First\ncontinued" && blocks[2].kind == "bullet" && blocks[3].kind == "rule", "Headings and bullets have separate reading blocks")
        let selectableSentences = SentenceHighlights.sentences("The first result held. The second result failed? A third result surprised everyone!")
        check(selectableSentences == ["The first result held.", "The second result failed?", "A third result surprised everyone!"], "Paper prose splits into selectable sentences")
        let selectedRanges = SentenceHighlights.ranges(in: "One result. Keep this result. Final result.", matching: ["Keep this result."])
        check(selectedRanges.map { String("One result. Keep this result. Final result."[$0]) } == ["Keep this result."], "Only chosen sentences receive highlight ranges")
        check(SentenceHighlights.candidates(in: "**First result** held. Second result failed.") == ["First result held.", "Second result failed."], "Sentence chooser presents readable prose without Markdown markers")
        check(TextHighlightSelection.normalized("  Keep this exact sentence.\n") == "Keep this exact sentence.", "Mouse selection is normalized before saving")
        check(TextHighlightSelection.menuTitle(selection: "Keep this exact sentence.", highlighted: ["Keep this exact sentence."]) == "Remove Highlight", "Context menu offers removal for an existing highlight")
        check(TextHighlightSelection.menuTitle(selection: "New sentence.", highlighted: []) == "Highlight Selection", "Context menu offers highlighting for a new selection")
        check(ReadingTextAppearance.foregroundColor(for: .dark) == .white, "Selectable paper text is white in dark appearance")
        let chicago = TimeZone(identifier: "America/Chicago")!
        let utc = ISO8601DateFormatter()
        check(Day.due(now: utc.date(from: "2026-09-11T13:59:00Z")!, existing: [], timeZone: chicago) == nil, "No generation before 9 a.m. local")
        check(Day.due(now: utc.date(from: "2026-09-11T14:00:00Z")!, existing: [], timeZone: chicago) == "2026-09-11", "Generate at 9 a.m. Chicago")
        check(Day.due(now: utc.date(from: "2026-09-11T21:30:00Z")!, existing: [], timeZone: chicago) == "2026-09-11", "Catch up after afternoon wake")
        check(Day.due(now: utc.date(from: "2026-09-11T21:30:00Z")!, existing: ["2026-09-11"], timeZone: chicago) == nil, "No duplicate after wake")
        check(Day.due(now: utc.date(from: "2026-11-02T14:59:00Z")!, existing: [], timeZone: chicago) == nil, "DST fall transition preserves 9 a.m. local")
        check(Day.due(now: utc.date(from: "2026-11-02T15:00:00Z")!, existing: [], timeZone: chicago) == "2026-11-02", "Winter 9 a.m. shift")
        let mondayMorning = DigestSchedule(hour: 8, minute: 30, weekdays: [2])
        check(mondayMorning.due(now: utc.date(from: "2026-09-14T13:29:00Z")!, existing: [], timeZone: chicago) == nil, "Custom schedule waits for its selected time")
        check(mondayMorning.due(now: utc.date(from: "2026-09-14T13:30:00Z")!, existing: [], timeZone: chicago) == "2026-09-14", "Custom schedule runs on a selected weekday")
        check(mondayMorning.due(now: utc.date(from: "2026-09-15T16:00:00Z")!, existing: [], timeZone: chicago) == nil, "Custom schedule skips unselected weekdays")
        check(mondayMorning.due(now: utc.date(from: "2026-09-14T20:00:00Z")!, existing: ["2026-09-14"], timeZone: chicago) == nil, "Custom schedule does not duplicate an issue")
        check(mondayMorning.label(locale: Locale(identifier: "en_US_POSIX"), timeZone: chicago) == "Mon at 8:30 AM", "Custom schedule has a concise readable label")
        check(Day.parse("2026-02-30") == nil && Day.parse("../../evil") == nil && Day.parse("2026-9-1") == nil, "Reject invalid dates and path traversal")
        check(normalizedDOI(" DOI: 10.1038/ABC ") == "10.1038/abc", "Canonical DOI normalization")
        check(safeWebURL("javascript:alert(1)") == nil && safeWebURL("file:///etc/passwd") == nil && safeWebURL("https://www.nature.com") != nil, "External links allow HTTP(S) only")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("biodesk-checks-" + UUID().uuidString)
        let lib = try Library(root: root)
        let legacyReaderState = try lib.decoder.decode(ReaderState.self, from: Data(#"{"bookmarked":[],"read":[]}"#.utf8))
        check(legacyReaderState.highlights.isEmpty && legacyReaderState.sentenceHighlights.isEmpty, "Older reader state opens with no highlights")
        let materializedSchema = try Resources.digestSchema(library: lib)
        check(materializedSchema.path.contains("/resources/digest-schema.json") && materializedSchema.path.hasPrefix(root.path), "Codex schema is materialized outside app bundle")
        let schemaText = try String(contentsOf: materializedSchema)
        check(schemaText.contains("\"schemaVersion\"") && schemaText.contains("\"story\""), "Materialized Codex schema includes the reader story")
        // Fictional metadata exercises archive loading without distributing a user's library.
        let dates = ["2026-09-01", "2026-09-02"]
        for date in dates {
            let papers = (1...4).map { number in
                Paper(role: number == 1 ? "main" : "notable", title: "Synthetic fixture \(date) \(number)",
                      journal: "Example journal", publicationDate: date, doi: "", url: "https://example.org/\(date)/\(number)",
                      authors: "Test author", affiliations: "Example lab", field: "Biology",
                      system: "Model cells", methods: "Illustrative assay", sections: [PaperSection(heading: "Result", body: "Example result.")])
            }
            let fixture = Digest(date: date, title: "Synthetic fixture", overview: "An example finding.",
                                 selectionNote: "Synthetic test data.", papers: papers)
            try fixture.validate()
            try lib.add(fixture)
            check(fixture.papers.count == 4, "Imported synthetic issue \(date)")
        }
        let loaded = try lib.load()
        check(loaded.count == dates.count, "Archive survives store reload")
        check(loaded.map(\.date) == loaded.map(\.date).sorted(by: >), "Archive sorted newest first")
        let issue = loaded[0]
        let defaultInterests = try lib.researchInterests()
        check(!defaultInterests.isActive && defaultInterests.matches(issue), "Existing libraries retain the broad digest default")
        let interests = ResearchInterests(fields: [.synthetic, .epigenetics], customTopics: "CRISPR, cell-free expression\ncrispr,  ")
        check(interests.topics == ["CRISPR", "cell-free expression"] && interests.fieldNames.count == 2, "Research fields and custom topics are normalized and deduplicated")
        var targetedPaper = issue.papers[0]
        targetedPaper.title = "Engineering an artificial transcription system"
        targetedPaper.field = "Synthetic biology"
        targetedPaper.system = ""
        targetedPaper.methods = ""
        targetedPaper.sections = [PaperSection(heading: "Core finding", body: "The experiment uses cell free expression.")]
        var unrelatedPaper = targetedPaper
        unrelatedPaper.title = "Sleep circuitry"
        unrelatedPaper.field = "Neuroscience"
        unrelatedPaper.sections = [PaperSection(heading: "Core finding", body: "The sleep experiment found a circuit response.")]
        check(interests.matchingLabels(for: targetedPaper).contains(ResearchField.synthetic.rawValue) && interests.matchingLabels(for: targetedPaper).contains("cell-free expression"), "Archive matches canonical fields and normalized topic phrases")
        check(!interests.matches(unrelatedPaper), "Unrelated papers do not match selected interests")
        var topicOnly = unrelatedPaper
        topicOnly.methods = "CRISPR interference"
        check(interests.matches(topicOnly), "A custom topic can match a paper outside the selected preset fields")
        let shortTopic = ResearchInterests(customTopics: "PAP")
        topicOnly.methods = "paper-based assay"
        check(!shortTopic.matches(topicOnly), "Topic matching respects word boundaries")
        var relevantIssue = issue
        relevantIssue.date = "2026-10-10"
        relevantIssue.papers = [unrelatedPaper, targetedPaper]
        var irrelevantIssue = issue
        irrelevantIssue.date = "2026-10-11"
        irrelevantIssue.papers = [unrelatedPaper]
        check(interests.matches(relevantIssue) && !interests.matches(irrelevantIssue), "An issue matches when any saved paper is relevant")
        check(issue.readerTitle == issue.title, "Reader headline uses the issue's short summary title")
        check(issue.readerStory.contains("Today’s plot begins with"), "Older archives receive a local story fallback")
        setenv("BIODESK_LIBRARY", root.path, 1)
        let model = AppModel()
        model.issues = [irrelevantIssue, relevantIssue]
        model.select(irrelevantIssue.id, markAsRead: false)
        model.updateResearchInterests(interests)
        let storedInterests = try lib.researchInterests()
        check(storedInterests == interests && model.researchInterests == interests, "Research interests persist to the local library")
        model.setInterestFilter(true)
        check(model.visibleIssues.map(\.id) == [relevantIssue.id] && model.selectedDate == relevantIssue.id && !model.state.read.contains(relevantIssue.id), "Archive interest filter shows and selects matching issues without marking them read")
        model.updateResearchInterests(ResearchInterests())
        check(!model.filterByInterests && model.visibleIssues.count == 2, "Clearing interests restores the broad archive")
        model.issues = loaded
        model.select(issue.id, markAsRead: false)
        let archiveFile = lib.issuesURL.appendingPathComponent(issue.id + ".json")
        let originalArchive = try Data(contentsOf: archiveFile)
        let mainID = issue.papers[0].id
        let otherID = issue.papers[1].id
        check(model.readingExperience.mode(for: mainID) == .fullDigest, "An existing library starts in Full digest")
        model.setDefaultReadingMode(.focused)
        model.setReadingMode(.guided, for: mainID)
        model.setReadingMode(.fullDigest, for: mainID)
        model.setReadingMode(.guided, for: mainID)
        check(model.readingExperience.mode(for: mainID) == .guided &&
              model.readingExperience.mode(for: otherID) == .focused, "Reading view switches affect only the selected paper")
        let reopened = AppModel()
        check(reopened.readingExperience == model.readingExperience, "Per-paper and default reading preferences persist")
        model.setReadingMode(nil, for: mainID)
        check(model.readingExperience.mode(for: mainID) == .focused, "Removing an override restores the default")
        let previousPreferences = Data(#"{"version":1,"defaultMode":"focused","paperModes":{"example":"guided"},"guidePositions":{"example":4}}"#.utf8)
        let decodedPreferences = try JSONDecoder().decode(ReadingExperience.self, from: previousPreferences)
        check(decodedPreferences.mode(for: "example") == .guided && decodedPreferences.mode(for: "other") == .focused,
              "Older guide progress files retain reader preferences")
        model.setDefaultReadingMode(.fullDigest)
        let finalArchive = try Data(contentsOf: archiveFile)
        check(originalArchive == finalArchive && model.selectedIssue?.id == issue.id && model.selectedPaper?.id == mainID,
              "Adaptive reading leaves the canonical archive and selection intact")
        var legacyHeadings = issue.papers[0]
        legacyHeadings.sections = [
            PaperSection(heading: "1. Paper Information", body: "Legacy metadata."),
            PaperSection(heading: "3. What Was Already Known?", body: "**Prior work** measured a response. The context was restricted."),
            PaperSection(heading: "11. Limitaciones y debilidades", body: "La muestra era pequeña.")
        ]
        check(ReadingTopic.known.section(in: legacyHeadings)?.index == 1 &&
              ReadingTopic.known.section(in: legacyHeadings)?.excerpt.hasPrefix("Prior work") == true &&
              ReadingTopic.limitations.section(in: legacyHeadings)?.index == 2 &&
              ReadingTopic.evidence.section(in: legacyHeadings) == nil, "Focused view finds legacy and localized headings and leaves unavailable evidence blank")
        legacyHeadings.methods = "The researchers measured the response in two groups."
        check(GuidedReadingCard.bigPicture.context(in: legacyHeadings)?.hasPrefix("Prior work") == true &&
              GuidedReadingCard.experiment.context(in: legacyHeadings) == legacyHeadings.methods &&
              GuidedReadingCard.result.context(in: legacyHeadings) == nil &&
              GuidedReadingCard.limits.context(in: legacyHeadings) == "La muestra era pequeña.",
              "Guided reading draws on saved excerpts and skips unavailable results")
        let candidateTerms = ["gene", "control", "readout", "染色质", "experiment"].map {
            JargonEntry(term: $0, explanation: "Fixture definition.")
        }
        let usefulTerms = GuidedReadingCard.keyTerms(for: ["A degenerate control readout. 研究染色质结构。 An experiment."], from: candidateTerms)
        check(usefulTerms.map(\.term) == ["control", "readout", "染色质"], "The guide shows up to three matching glossary terms")
        check(SummaryLanguage.chinese.ui("Paperase settings") == "Paperase 设置" &&
              SummaryLanguage.spanish.ui("Local server address") == "Dirección del servidor local" &&
              SummaryLanguage.spanish.ui("%d issues", 3) == "3 ediciones" &&
              SummaryLanguage.english.ui("Language") == "Language",
              "App language loads Simplified Chinese and Spanish settings strings and plural counts")
        var translation = DigestTranslation(issue)
        translation.language = .spanish
        translation.title = "Resumen de prueba"
        translation.papers[0].sections[0].body = "Contexto del ejemplo."
        let originalIDs = issue.papers.map(\.id)
        let translated = try lib.saveTranslation(translation, for: issue, language: .spanish)
        let cached = try lib.translation(for: issue, language: .spanish)
        let originalAfterTranslation = try Data(contentsOf: archiveFile)
        check(translated.papers.map(\.id) == originalIDs && translated.papers.map(\.url) == issue.papers.map(\.url) &&
              cached == translated && translated.title == "Resumen de prueba" && originalArchive == originalAfterTranslation,
              "Translation caches separately and keeps archive bytes, paper identities, and sources")
        var changedSource = issue
        changedSource.selectionNote += " Revised coverage."
        let expiredCache = try lib.translation(for: changedSource, language: .spanish)
        check(expiredCache == nil, "A cache is only reused for the source digest that was translated")
        rejects("A translation cannot remove papers") {
            var incomplete = translation
            incomplete.papers.removeLast()
            _ = try incomplete.applying(to: issue, language: .spanish)
        }
        rejects("A translation cannot add or distract from source links") {
            var wrongLink = translation
            wrongLink.papers[0].sections[0].body += " [Example](https://example.org/replacement)"
            _ = try wrongLink.applying(to: issue, language: .spanish)
        }
        rejects("A translation in the wrong language is rejected") {
            _ = try translation.applying(to: issue, language: .chinese)
        }
        let storedTerm = JargonEntry(term: "Test cached term", explanation: "Definition already saved.")
        model.state.jargon[issue.papers[0].id] = [storedTerm]
        model.followUpEngine = .lmStudio
        let originalModel = model.lmStudioModel
        model.lmStudioModel = ""
        model.showSettings = false
        await model.explainJargon("test cached term", paperID: issue.papers[0].id)
        check(model.jargonResult == storedTerm && !model.showSettings && !model.busy, "A cached definition opens with no active model or connection")
        model.lmStudioModel = originalModel
        model.jargonResult = nil
        model.state.jargon.removeValue(forKey: issue.papers[0].id)
        check(ResearchField.allCases.allSatisfy { field in
            SummaryLanguage.allCases.allSatisfy { FieldGlossary.entries(in: field.rawValue, language: $0).count >= 2 }
        }, "The bundled glossary covers every research field in all three languages")
        check(FieldGlossary.entries(in: "Synthetic biology", language: .english).contains { $0.term == "Cell-free protein synthesis" }, "Paper field aliases find relevant definitions")
        check(FieldGlossary.entries(in: "Unclassified", language: .english).isEmpty, "Unclassified papers do not display unrelated definitions")
        check(FieldGlossary.definition(for: "CFPS", in: ResearchField.plant.rawValue, language: .english) == nil, "Configured field limits offline term matching")
        let generatedDefinition = JargonEntry(term: "CFPS", explanation: "This paper uses the term in a specific way.")
        check(!FieldGlossary.entries(in: ResearchField.synthetic.rawValue, language: .spanish, excluding: [generatedDefinition])
            .contains { $0.term == "Síntesis de proteínas libre de células" }, "Field glossary avoids duplicating a paper-specific alias")
        var glossaryIssue = issue
        glossaryIssue.language = .spanish
        glossaryIssue.papers[0].field = ResearchField.synthetic.rawValue
        model.issues = [glossaryIssue]
        let previousEngine = model.followUpEngine
        let previousModel = model.lmStudioModel
        model.followUpEngine = .lmStudio
        model.lmStudioModel = ""
        let originalRuns = try FileManager.default.contentsOfDirectory(atPath: lib.runsURL.path)
        await model.explainJargon("(CFPS)", paperID: glossaryIssue.papers[0].id)
        check(model.jargonResult?.term == "Síntesis de proteínas libre de células" && !model.showSettings, "Selecting a glossary alias returns the paper-language definition without an AI model")
        let finalRuns = try FileManager.default.contentsOfDirectory(atPath: lib.runsURL.path)
        check(originalRuns == finalRuns && model.state.jargon.isEmpty, "Offline lookup starts no run and does not write duplicate definitions")
        model.jargonResult = nil
        model.followUpEngine = previousEngine
        model.lmStudioModel = previousModel
        model.issues = loaded
        model.scheduleHour = 8; model.scheduleMinute = 30; model.scheduleWeekdays = [2]
        check(model.digestSchedule == mondayMorning, "App settings produce the selected digest schedule")
        model.showSidebar = true; model.toggleSidebar()
        check(!model.showSidebar, "Sidebar can be hidden")
        model.toggleSidebar()
        check(model.showSidebar, "Sidebar can always be restored")
        check(model.state.read.isEmpty, "Initial archive selection does not auto-read")
        let highlightKey = HighlightKey.section(paperID: issue.papers[0].id, index: 0)
        let highlightedSentence = "This specific result deserves attention."
        model.toggleSentenceHighlight(highlightedSentence, in: highlightKey)
        let highlightedState = try lib.readState()
        check(model.highlightedSentences(in: highlightKey).contains(highlightedSentence) && highlightedState.sentenceHighlights[highlightKey]?.contains(highlightedSentence) == true, "Sentence highlight persists locally")
        model.toggleSentenceHighlight(highlightedSentence, in: highlightKey)
        check(model.highlightedSentences(in: highlightKey).isEmpty, "Sentence highlight can be removed")
        model.select(issue.id)
        let clickedState = try lib.readState()
        check(clickedState.read.contains(issue.id), "Clicking an issue persists read status")
        model.select(issue.id)
        check(model.state.read == clickedState.read, "Repeated selection is idempotent")
        model.markRead()
        let unreadState = try lib.readState()
        check(!unreadState.read.contains(issue.id), "Manual mark-unread remains available")
        model.select("unknown-date")
        check(model.selectedDate == issue.id && !model.state.read.contains("unknown-date"), "Unknown selection cannot pollute read state")
        let oldFont = model.fontSize
        let readingScroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        ReaderZoom.configure(readingScroll)
        check(readingScroll.allowsMagnification && readingScroll.minMagnification == 0.75 && readingScroll.maxMagnification == 2.5, "Reader scroll view enables native two-axis magnification")
        check(!ReaderZoom.shouldApply(programmatic: 1, current: 1.6, whileLiveMagnifying: true), "Reader never reapplies zoom during a live pinch")
        check(ReaderZoom.shouldApply(programmatic: 1, current: 1.6, whileLiveMagnifying: false), "Reader reset applies after a pinch completes")
        model.setReaderZoom(4)
        check(model.readerZoom == 2.5 && model.fontSize == oldFont, "Reader zoom clamps without changing font preference")
        model.setReaderZoom(0.1)
        check(model.readerZoom == 0.75, "Reader zoom has a readable minimum")
        model.setReaderZoom(1)
        check(model.readerZoom == 1 && model.fontSize == oldFont, "Reader zoom reset preserves typography")
        let workflowStore = WorkflowStore(library: lib, defaultURL: Resources.directory.appendingPathComponent("digest-instructions.txt"))
        let defaultWorkflow = try workflowStore.defaultText()
        check(defaultWorkflow.contains("7. Experimental Logic and Evidence"), "Bundled workflow uses the paper-summary-format evidence section")
        check(defaultWorkflow.contains("1. Background\n") && !defaultWorkflow.contains("same page"), "Section 2 is named Background without the old same-page label")
        check(defaultWorkflow.contains("separate jargon array") && defaultWorkflow.contains("plain-language explanation"), "Background uses a separate jargon glossary")
        check(defaultWorkflow.contains("strictly to background") && defaultWorkflow.contains("Do not preview the paper's methods, results, conclusions, or evidence"), "Background remains separate from the paper's evidence")
        check(MainPaperFormat.sectionHeadings.count == 12 && MainPaperFormat.sectionHeadings.allSatisfy(defaultWorkflow.contains), "Bundled workflow contains all 12 skill sections")
        check(defaultWorkflow.contains("colocalization does not prove binding") && defaultWorkflow.contains("necessity does not prove sufficiency"), "Experimental evidence includes figure-level causal guardrails")
        check(defaultWorkflow.contains("2,200-3,500 words") && defaultWorkflow.contains("at least 650 words"), "Bundled workflow requires conversation-level main-paper depth")
        check(defaultWorkflow.contains("complete main paper") && defaultWorkflow.contains("captions-only page is not sufficient"), "Bundled workflow requires genuine full-text access")
        var structuredIssue = issue
        structuredIssue.date = "2026-10-20"
        let mainIndex = structuredIssue.papers.firstIndex(where: { $0.role == "main" })!
        structuredIssue.papers[mainIndex].sections = MainPaperFormat.sectionHeadings.map { PaperSection(heading: $0, body: "- Verified section content.") }
        rejects("Generated shallow main paper rejected") { try structuredIssue.validate(expectedDate: "2026-10-20") }
        structuredIssue.papers[mainIndex].sections = MainPaperFormat.sectionHeadings.map { heading in
            let count: Int
            switch heading {
            case "1. Background": count = MainPaperFormat.minimumBackgroundWords
            case "5. Why These Methods?": count = MainPaperFormat.minimumMethodsWords
            case "7. Experimental Logic and Evidence": count = MainPaperFormat.minimumEvidenceWords
            case "10. Limitations / Weaknesses": count = MainPaperFormat.minimumLimitationsWords
            default: count = 100
            }
            return PaperSection(heading: heading, body: "- " + String(repeating: "verified ", count: count))
        }
        try structuredIssue.validate(expectedDate: "2026-10-20")
        var unnumberedIssue = structuredIssue
        for index in unnumberedIssue.papers[mainIndex].sections.indices {
            unnumberedIssue.papers[mainIndex].sections[index].heading = SummaryLanguage.english.headings[index]
        }
        let normalizedIssue = try Digest.decodeGenerated(from: lib.encoder.encode(unnumberedIssue), using: lib.decoder)
        try normalizedIssue.validate(expectedDate: "2026-10-20")
        check(normalizedIssue == structuredIssue, "Generated digest restores missing heading numbers without altering paper content")
        unnumberedIssue.papers[mainIndex].sections[0].body = "Too short."
        let shallow = try Digest.decodeGenerated(from: lib.encoder.encode(unnumberedIssue), using: lib.decoder)
        rejects("Adding heading numbers still rejects a shallow main paper") { try shallow.validate(expectedDate: "2026-10-20") }
        unnumberedIssue.papers[mainIndex].sections[0].heading = "2. Background"
        let wrongNumber = try Digest.decodeGenerated(from: lib.encoder.encode(unnumberedIssue), using: lib.decoder)
        check(!MainPaperFormat.matches(wrongNumber.papers[mainIndex].sections), "A wrong explicit section number is not normalized")
        var malformedStructure = structuredIssue
        malformedStructure.papers[mainIndex].sections.swapAt(4, 5)
        malformedStructure = try Digest.decodeGenerated(from: lib.encoder.encode(malformedStructure), using: lib.decoder)
        rejects("Generated main paper with reordered sections rejected") { try malformedStructure.validate(expectedDate: "2026-10-20") }
        var malformedGeneratedIssue = structuredIssue
        malformedGeneratedIssue.papers[mainIndex].sections = MainPaperFormat.sectionHeadings.map {
            PaperSection(heading: $0.replacingOccurrences(of: ". ", with: ") "), body: "- Too short.")
        }
        let formatFailure = MainPaperFormat.depthFailure(malformedGeneratedIssue.papers[mainIndex].sections)!
        let repairPrompt = try Resources.digestRepairPrompt(date: "2026-10-20", library: lib, issues: loaded, failedDigest: malformedGeneratedIssue, failure: formatFailure)
        check(repairPrompt.contains("1. Background") && repairPrompt.contains("12. Research Takeaway") && repairPrompt.contains("at least 1,800 words") && repairPrompt.contains("Rewrite the complete JSON object"), "Malformed or shallow generated digest receives an exact-format repair pass")
        try "CUSTOM WORKFLOW TEST: emphasize causal interventions".write(to: root.appendingPathComponent("digest-workflow.md"), atomically: true, encoding: .utf8)
        check(SummaryLanguage.chinese.displayHeading("2. Background") == "1. 背景" && SummaryLanguage.spanish.displayHeading("12. Research Takeaway") == "12. Conclusión para la investigación", "Localized headings preserve legacy identity and remove section one citation")
        check(MainPaperFormat.wordCount("中文词语") == 2 && MainPaperFormat.isPaperInformation("1. Paper Information"), "Chinese depth counting and legacy metadata filter")
        let savedGlossary = JargonGlossary.merged(generated: [JargonEntry(term: "Chromatin", explanation: "Old")], saved: [JargonEntry(term: " chromatin ", explanation: "New"), JargonEntry(term: "RNA", explanation: "RNA definition")])
        check(savedGlossary.count == 2 && savedGlossary.first?.explanation == "New", "Glossary persists unique normalized terms")
        var jargonState = ReaderState(); jargonState.jargon["fixture"] = savedGlossary
        try lib.saveState(jargonState)
        let persistedJargonState = try lib.readState()
        check(persistedJargonState.jargon["fixture"] == savedGlossary, "Glossary survives reopening the archive")
        let spanishPrompt = try Resources.digestPrompt(date: "2026-09-12", library: lib, issues: loaded, language: .spanish)
        check(spanishPrompt.contains("Spanish (Español)") && spanishPrompt.contains("language field to es"), "Language selection changes the generation prompt")
        let customPrompt = try Resources.digestPrompt(date: "2026-09-12", library: lib, issues: loaded)
        check(customPrompt.contains("CUSTOM WORKFLOW TEST") && customPrompt.contains("3-7 word editorial summary title") && customPrompt.contains("40-80 word story"), "Fresh Codex run requests a short issue title and paper story")
        check(!customPrompt.contains("<research_interests>"), "Broad mode keeps the existing daily selection workflow")
        let focusedPrompt = try Resources.digestPrompt(date: "2026-09-12", library: lib, issues: loaded, interests: interests)
        check(focusedPrompt.contains("<research_interests>") && focusedPrompt.contains("Synthetic biology & bioengineering") && focusedPrompt.contains("cell-free expression") && focusedPrompt.contains("specific topics greater weight") && focusedPrompt.contains("FULL-TEXT GATE") && focusedPrompt.contains("do not fill the issue with unrelated papers"), "Daily Codex selection prioritizes saved interests while preserving full-text and relevance gates")
        let noPaperDigest = Digest(date: "2026-09-12", title: "No verified paper", overview: "", story: "", selectionNote: "The first candidates lacked complete full text.", papers: [], importedMarkdown: nil)
        check(DigestRecovery.needsAlternative(noPaperDigest), "A zero-paper safety response triggers an alternative-paper search")
        let recoveryPrompt = try Resources.digestRecoveryPrompt(date: "2026-09-12", library: lib, issues: loaded, failedSelectionNote: noPaperDigest.selectionNote)
        check(recoveryPrompt.contains("continue searching") && recoveryPrompt.contains("PubMed Central") && recoveryPrompt.contains("90 days") && recoveryPrompt.contains("Do not return an empty papers array"), "Alternative search widens to accessible primary papers instead of stopping empty")
        let focusedRecovery = try Resources.digestRecoveryPrompt(date: "2026-09-12", library: lib, issues: loaded, failedSelectionNote: noPaperDigest.selectionNote, interests: interests)
        let focusedRepair = try Resources.digestRepairPrompt(date: "2026-10-20", library: lib, issues: loaded, failedDigest: malformedGeneratedIssue, failure: formatFailure, interests: interests)
        check(focusedRecovery.contains("<research_interests>") && focusedRecovery.contains("cell-free expression") && focusedRepair.contains("<research_interests>") && focusedRepair.contains("Preserve the verified paper choices"), "Alternative search and format repair retain the same research preferences")
        check(ErrorReport.classify("No fully verified main paper was found for your research interests.").code == "BD-INT-001", "Research-interest search exhaustion has a dedicated error workflow")
        var style = DigestStyle()
        let suggestion = try DigestStyle.Suggestion.decode(#"{"reply":"I will tighten the prose.","instructions":"Keep explanations under four sentences per paragraph."}"#)
        style.record(advice: "Keep paragraphs short.", suggestion: suggestion)
        try lib.saveDigestStyle(style)
        model.loadDigestStyle()
        check(model.digestStyle == style, "The style conversation and proposal survive reopening")
        let pendingPrompt = try Resources.digestPrompt(date: "2026-09-12", library: lib, issues: loaded)
        check(!pendingPrompt.contains(suggestion.instructions), "An unapplied proposal stays out of the digest prompt")
        let editingPrompt = try style.conversationPrompt(workflow: workflowStore.load(), advice: "Keep the citations on separate lines.")
        check(editingPrompt.contains("CUSTOM WORKFLOW TEST") && editingPrompt.contains("Keep paragraphs short.") && editingPrompt.contains(suggestion.instructions), "Style editing uses the current workflow and conversation")
        model.applyDigestStyle()
        let appliedPrompt = try Resources.digestPrompt(date: "2026-09-12", library: lib, issues: loaded)
        check(appliedPrompt.contains(suggestion.instructions) && appliedPrompt.contains("CUSTOM WORKFLOW TEST") &&
              appliedPrompt.contains("FULL-TEXT GATE") && appliedPrompt.contains("at least 650 words"), "The applied style augments the workflow without relaxing its research checks")
        model.resetDigestStyle()
        let afterReset = try Resources.digestPrompt(date: "2026-09-12", library: lib, issues: loaded)
        check(!afterReset.contains(suggestion.instructions) && afterReset.contains("CUSTOM WORKFLOW TEST"), "Reset clears the conversation while preserving the existing workflow")
        let styleArgs = CodexRunner.arguments(output: URL(fileURLWithPath: "/tmp/style"), schema: URL(fileURLWithPath: "/tmp/style-schema"), model: "", webSearch: false)
        check(styleArgs.contains("web_search=\"disabled\"") && !styleArgs.contains("--search") && styleArgs.contains("--output-schema"), "Style requests use structured output with web search disabled")
        let testImportLibrary = try Library(root: root.appendingPathComponent("import-test"))
        let imported = try testImportLibrary.importDigest(from: lib.encoder.encode(structuredIssue))
        let reloadedImport = try testImportLibrary.load().first
        check(imported.isImported && reloadedImport?.isImported == true && !structuredIssue.isImported, "A local JSON import persists its origin")
        model.issues = [issue, imported]
        model.filter = "Imported digest"
        check(model.visibleIssues.map(\.id) == [imported.id], "Imported digest shows only imported issues")
        model.issues = loaded
        model.filter = "All issues"
        check(CodexConnection.arguments(login: true) == ["login"] && CodexConnection.arguments(login: false) == ["login", "status"], "Connection actions invoke Codex directly without shell or credential paths")
        check(CodexConnection.summary(exitStatus: 0) == "Connected to Codex" && CodexConnection.summary(exitStatus: 1) == "Not connected — choose Connect Codex", "Connection status is explicit and never exposes command output")
        let connection = CodexConnection()
        let connected = try await connection.run(login: false, executable: URL(fileURLWithPath: "/usr/bin/true"))
        check(connected == 0, "Connection process completes asynchronously without reading credentials")
        rejects("Existing issue cannot be overwritten") { try lib.add(issue) }
        rejects("Previously covered paper rejected") { try issue.validate(covered: lib.covered(loaded)) }
        var wrongDate = issue; wrongDate.date = "2026-99-77"
        rejects("Generated invalid reporting date rejected") { try wrongDate.validate() }
        var repeated = issue; repeated.papers[1] = repeated.papers[0]; repeated.papers[1].role = "notable"
        rejects("Repeated paper inside issue rejected") { try repeated.validate() }
        var noSource = issue; noSource.papers[0].url = "javascript:bad"
        rejects("Unsafe source URL rejected") { try noSource.validate() }
        let paperA = issue.papers[0], paperB = issue.papers[1]
        let discussion = [ChatMessage(role: "user", text: "Which evidence is causal?"), ChatMessage(role: "assistant", text: "A saved answer.")]
        try lib.saveMessages(discussion, for: paperA.id)
        let diskChat = try lib.messages(for: paperA.id), otherChat = try lib.messages(for: paperB.id)
        check(diskChat.map(\.text) == discussion.map(\.text) && diskChat.map(\.id) == discussion.map(\.id) && otherChat.isEmpty, "Per-paper discussions persist and remain isolated")
        let context = ContextBuilder.followUp(paper: paperA, messages: discussion, question: "What next?")
        check(context.contains(paperA.title) && !context.contains(paperB.title), "Follow-up includes selected paper, not entire archive")
        let longChat = (0..<100).map { i in ChatMessage(role: "user", text: "MESSAGE-\(i) " + String(repeating: "x", count: 2000)) }
        let bounded = ContextBuilder.followUp(paper: paperA, messages: longChat, question: "Latest question")
        check(bounded.contains("MESSAGE-99") && !bounded.contains("MESSAGE-0 "), "Long discussion uses bounded recent context")
        var state = ReaderState(); state.bookmarked.insert(issue.id); state.read.insert(issue.id); try lib.saveState(state)
        let savedState = try lib.readState()
        check(savedState.bookmarked.contains(issue.id) && savedState.read.contains(issue.id), "Bookmarks and read state survive reload")
        let corrupt = lib.issuesURL.appendingPathComponent("broken.json")
        try Data("{bad json".utf8).write(to: corrupt)
        rejects("Corrupt archive is reported rather than silently skipped") { _ = try lib.load() }
        check(FileManager.default.fileExists(atPath: corrupt.path), "Corrupt file preserved for recovery")
        print("\n\(count) checks passed using an isolated test library.")
    }
}
