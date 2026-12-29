import SwiftUI
import AppKit
import ServiceManagement

let leafGreen = Color(red: 0.18, green: 0.43, blue: 0.33)

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                if model.showSidebar { SidebarView().frame(minWidth: 230, idealWidth: 260, maxWidth: 300) }
                VStack(spacing: 0) {
                    toolbar
                    Divider()
                    if let digest = model.selectedIssue { ReaderView(digest: digest).id(digest.id) }
                    else { emptyState }
                }.frame(minWidth: 500, maxWidth: .infinity)
                if model.showChat { ChatView().frame(minWidth: 300, idealWidth: 340, maxWidth: 440) }
            }
            Divider()
            HStack(spacing: 9) {
                if model.busy { ProgressView().controlSize(.small).scaleEffect(0.65).frame(width: 16, height: 16) }
                else { Circle().fill(model.error == nil ? leafGreen : .orange).frame(width: 6, height: 6) }
                Text(model.status).lineLimit(1)
                Spacer()
                if model.busy { Button("Cancel") { model.runner.cancel() }.buttonStyle(.plain) }
                Text("LOCAL LIBRARY").font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1)
            }.font(.system(size: 11)).foregroundColor(.secondary).padding(.horizontal, 18).frame(height: 30).background(Color(nsColor: .windowBackgroundColor))
            if let error = model.error {
                ErrorReportView(report: error) { model.error = nil }
            }
        }
        .tint(leafGreen)
        .background(Color(nsColor: .windowBackgroundColor))
        .alert(item: $model.jargonResult) { entry in Alert(title: Text(entry.term), message: Text(entry.explanation), dismissButton: .default(Text("Done"))) }
        .sheet(isPresented: $model.showSettings) { PreferencesView().environmentObject(model) }
        .sheet(isPresented: $model.showResearchInterests) { ResearchInterestsSheet().environmentObject(model) }
    }
    var toolbar: some View {
        HStack {
            HStack {
                Button { model.toggleSidebar() } label: { Image(systemName: "sidebar.left") }.help(model.showSidebar ? "Hide library sidebar" : "Show library sidebar")
                Divider().frame(height: 16)
                Text(model.selectedDate ?? "Your library").font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundColor(.secondary)
            }
            Spacer()
            HStack {
                Button { model.importIssue() } label: { Label("Import digest", systemImage: "square.and.arrow.down") }
                    .help("Import a Paperase JSON digest")
                Button { model.fontSize = max(13, model.fontSize - 1); model.savePreferences() } label: { Image(systemName: "textformat.size.smaller") }.help("Smaller text")
                Button { model.fontSize = min(23, model.fontSize + 1); model.savePreferences() } label: { Image(systemName: "textformat.size.larger") }.help("Larger text")
                Button { model.setReaderZoom(1) } label: { Text("\(Int((model.readerZoom * 100).rounded()))%") }.disabled(abs(model.readerZoom - 1) < 0.005).help("Reset reader zoom to 100%")
                Divider().frame(height: 16)
                Button { model.bookmark() } label: { Image(systemName: model.state.bookmarked.contains(model.selectedDate ?? "") ? "bookmark.fill" : "bookmark") }.help("Save issue")
                Button { model.markRead() } label: { Image(systemName: model.state.read.contains(model.selectedDate ?? "") ? "checkmark.circle.fill" : "checkmark.circle") }.help(model.state.read.contains(model.selectedDate ?? "") ? "Mark unread" : "Mark as read")
                Button { model.exportIssue() } label: { Image(systemName: "square.and.arrow.up") }.help("Export Markdown")
                Button { model.showChat.toggle() } label: { Image(systemName: "bubble.left.and.bubble.right") }.help("Show or hide paper discussion")
            }
        }.buttonStyle(.borderless).padding(.horizontal, 22).frame(height: 50).background(Color(nsColor: .windowBackgroundColor))
    }
    var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "books.vertical").font(.system(size: 48, weight: .ultraLight)).foregroundColor(leafGreen)
            Text("A home for your daily science.").font(.system(size: 28, design: .serif))
            Text("One paper in depth. Three worth a look.\nEvery issue and discussion, saved on your Mac.").multilineTextAlignment(.center).foregroundColor(.secondary)
            Button("Generate today’s issue") { Task { await model.generate() } }.buttonStyle(.borderedProminent)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SidebarView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "leaf.fill").font(.system(size: 24)).foregroundColor(leafGreen)
                VStack(alignment: .leading, spacing: 3) { Text("Paperase").font(.system(size: 25, weight: .semibold, design: .serif)); Text("THE DAILY RESEARCH READER").font(.system(size: 8, weight: .medium)).tracking(1.2).foregroundColor(.secondary) }
            }.padding(.horizontal, 22).padding(.top, 24).padding(.bottom, 25)
            HStack { Image(systemName: "magnifyingglass").foregroundColor(.secondary); TextField("Search your library", text: $model.search).textFieldStyle(.plain) }.padding(10).background(Color.primary.opacity(0.045)).cornerRadius(7).padding(.horizontal, 16)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
                ForEach(["All issues", "Unread", "Saved", "Imported digest"], id: \.self) { name in
                    Button { model.filter = name } label: {
                        Text(name).font(.system(size: 11, weight: model.filter == name ? .semibold : .regular))
                            .frame(maxWidth: .infinity).padding(.vertical, 7)
                            .background(model.filter == name ? leafGreen.opacity(0.12) : Color.clear).cornerRadius(6)
                    }.buttonStyle(.plain).foregroundColor(model.filter == name ? leafGreen : .secondary)
                }
            }.padding(.horizontal, 16).padding(.vertical, 17)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Research interests", systemImage: "scope").font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Button("Edit") { model.showResearchInterests = true }.buttonStyle(.borderless).font(.system(size: 11))
                }
                Text(model.researchInterests.summary).font(.system(size: 11)).foregroundColor(.secondary).lineLimit(3)
                Toggle("Only matching issues", isOn: Binding(get: { model.filterByInterests }, set: { model.setInterestFilter($0) }))
                    .toggleStyle(.checkbox).font(.system(size: 11)).disabled(!model.researchInterests.isActive)
                    .help("Show issues with at least one paper matching your saved fields or topics")
            }.padding(.horizontal, 22).padding(.bottom, 14)
            Divider().padding(.horizontal, 16)
            HStack { Text("ARCHIVE").tracking(1.4); Spacer(); Text("\(model.visibleIssues.count) issues") }.font(.system(size: 10, weight: .medium)).foregroundColor(.secondary).padding(.horizontal, 22).padding(.top, 18).padding(.bottom, 10)
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(model.visibleIssues) { digest in
                        Button { model.select(digest.id) } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                HStack {
                                    Text(formattedDate(digest.date)).font(.system(size: 11, weight: .medium)).foregroundColor(.secondary)
                                    Spacer()
                                    if model.state.bookmarked.contains(digest.id) { Image(systemName: "bookmark.fill").font(.system(size: 9)).foregroundColor(leafGreen) }
                                    if !model.state.read.contains(digest.id) { Circle().fill(leafGreen).frame(width: 5, height: 5) }
                                }
                                Text(digest.title).font(.system(size: 13, weight: .medium)).lineLimit(2).multilineTextAlignment(.leading)
                                Text(digest.papers.first?.journal ?? "Daily biology digest").font(.system(size: 10)).foregroundColor(.secondary).lineLimit(1)
                                if model.filterByInterests {
                                    let matches = digest.papers.filter { model.researchInterests.matches($0) }.count
                                    Text("\(matches) matching \(matches == 1 ? "paper" : "papers")").font(.system(size: 10, weight: .medium)).foregroundColor(leafGreen)
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(13).background(model.selectedDate == digest.id ? leafGreen.opacity(0.10) : .clear).cornerRadius(8)
                        }.buttonStyle(.plain)
                    }
                    if model.visibleIssues.isEmpty { Text("No matching issues").font(.callout).foregroundColor(.secondary).padding() }
                }.padding(.horizontal, 10)
            }
            Divider()
            VStack(alignment: .leading, spacing: 11) {
                Button { Task { await model.generate() } } label: { Label("Generate today’s issue", systemImage: "arrow.clockwise").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).disabled(model.busy)
                HStack {
                    Text(model.automatic ? "\(model.digestSchedule.label()) · wake catch-up" : "Automatic generation is off").font(.system(size: 10)).foregroundColor(.secondary).lineLimit(2)
                    Spacer()
                    Button { model.showSettings = true } label: { Image(systemName: "gearshape") }.buttonStyle(.plain).help("Settings")
                }
            }.padding(17)
        }.background(Color(nsColor: .controlBackgroundColor))
    }
    func formattedDate(_ date: String) -> String {
        guard let d = Day.parse(date) else { return date }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "EEE, MMM d"; return f.string(from: d).uppercased()
    }
}

struct ReaderView: View {
    @EnvironmentObject var model: AppModel
    let digest: Digest
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack { Text("DAILY BIOLOGY").tracking(2); Rectangle().frame(height: 1).opacity(0.25) }.font(.system(size: 10, weight: .semibold)).foregroundColor(leafGreen)
                Text(digest.readerTitle).font(.system(size: 34, weight: .regular, design: .serif)).fixedSize(horizontal: false, vertical: true)
                if !digest.readerStory.isEmpty { MarkdownText(text: digest.readerStory, size: model.fontSize + 1).foregroundColor(.secondary) }
                ForEach(digest.papers) { paper in
                    PaperView(paper: paper, language: digest.language ?? .english, imported: digest.isImported)
                    if paper.role == "main" {
                        let language = digest.language ?? .english
                        ReaderDisclosure(title: ReadingCopy("About this issue & source coverage", "本期摘要与来源范围", "Acerca de esta edición y sus fuentes").text(in: language),
                                         language: language) {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(digest.papers) { source in
                                    Text(source.title).font(.system(size: 13, weight: .semibold))
                                    Text([source.journal, source.publicationDate, source.doi.isEmpty ? "" : "DOI: " + source.doi, source.authors, source.affiliations, source.system, source.methods].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.system(size: 12)).foregroundColor(.secondary).textSelection(.enabled)
                                }
                                if !digest.selectionNote.isEmpty { MarkdownText(text: digest.selectionNote, size: 13).foregroundColor(.secondary) }
                            }.padding(.horizontal, 12)
                        }
                    }
                    if paper.id != digest.papers.last?.id { Divider().padding(.vertical, 7) }
                }
                Text("AI-assisted research notes · Verify critical claims against the linked original papers.").font(.system(size: 11)).foregroundColor(.secondary).padding(.top, 20)
            }.frame(maxWidth: 720, alignment: .leading).padding(.horizontal, 38).padding(.top, 35).padding(.bottom, 65).frame(maxWidth: .infinity)
                .background(ReaderMagnificationBridge().environmentObject(model).frame(width: 0, height: 0))
        }.background(Color(nsColor: .textBackgroundColor))
    }
}

// AppKit's scroll-view magnification keeps the sidebar, toolbar, and discussion fixed.
// Its document view grows in both axes, so a magnified page remains scrollable.
struct ReaderMagnificationBridge: NSViewRepresentable {
    @EnvironmentObject var model: AppModel
    final class Coordinator: NSObject {
        weak var scroll: NSScrollView?
        weak var model: AppModel?
        var observers: [NSObjectProtocol] = []
        var liveMagnifying = false
        deinit { observers.forEach(NotificationCenter.default.removeObserver) }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        let coordinator = context.coordinator
        coordinator.model = model
        DispatchQueue.main.async { configure(view, coordinator: coordinator, zoom: model.readerZoom) }
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {
        let coordinator = context.coordinator
        coordinator.model = model
        let zoom = model.readerZoom
        DispatchQueue.main.async { configure(view, coordinator: coordinator, zoom: zoom) }
    }
    private func configure(_ view: NSView, coordinator: Coordinator, zoom: Double) {
        guard let scroll = view.enclosingScrollView else { return }
        ReaderZoom.configure(scroll)
        if coordinator.scroll !== scroll {
            coordinator.observers.forEach(NotificationCenter.default.removeObserver)
            coordinator.observers = []
            coordinator.scroll = scroll
            scroll.magnification = zoom
            coordinator.observers.append(NotificationCenter.default.addObserver(forName: NSScrollView.willStartLiveMagnifyNotification, object: scroll, queue: .main) { [weak coordinator] _ in
                coordinator?.liveMagnifying = true
            })
            coordinator.observers.append(NotificationCenter.default.addObserver(forName: NSScrollView.didEndLiveMagnifyNotification, object: scroll, queue: .main) { [weak coordinator, weak scroll] _ in
                guard let coordinator, let scroll else { return }
                coordinator.liveMagnifying = false
                coordinator.model?.setReaderZoom(Double(scroll.magnification))
            })
        } else if ReaderZoom.shouldApply(programmatic: zoom, current: Double(scroll.magnification), whileLiveMagnifying: coordinator.liveMagnifying) {
            scroll.setMagnification(zoom, centeredAt: NSPoint(x: scroll.documentVisibleRect.midX, y: scroll.documentVisibleRect.midY))
        }
    }
}

struct PaperView: View {
    @EnvironmentObject var model: AppModel
    let paper: Paper
    var language: SummaryLanguage = .english
    var imported = false
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(paper.role == "main" ? "THE MAIN PAPER" : "WORTH A LOOK").font(.system(size: 10, weight: .semibold)).tracking(1.5).foregroundColor(leafGreen)
                Spacer()
                if let url = safeWebURL(paper.url) { Link(destination: url) { Label("Original paper", systemImage: "arrow.up.right").font(.system(size: 11)) } }
            }
            Text(paper.title).font(.system(size: paper.role == "main" ? 32 : 27, weight: .medium, design: .serif)).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            HStack(spacing: 8) {
                Text(paper.journal).fontWeight(.medium)
                if !paper.publicationDate.isEmpty { Text("·"); Text(paper.publicationDate) }
            }.font(.system(size: 12)).foregroundColor(.secondary)
            if !paper.field.isEmpty {
                Text(paper.field).font(.system(size: 12, weight: .medium)).foregroundColor(leafGreen).textSelection(.enabled)
            }
            let matchingInterests = model.researchInterests.matchingLabels(for: paper)
            if !matchingInterests.isEmpty {
                Label("Matches your interests: " + matchingInterests.joined(separator: " · "), systemImage: "scope")
                    .font(.system(size: 11, weight: .medium)).foregroundColor(leafGreen)
            }
            PaperReadingModePicker(paperID: paper.id, language: language)
            let mode = model.readingExperience.mode(for: paper.id)
            if mode == .fullDigest { fullDigest }
            else {
                AdaptivePaperReadingView(paper: paper, language: language, mode: mode, imported: imported)
                glossary
            }
            Button { model.selectPaper(paper.id); model.showChat = true } label: { Label("Discuss this paper", systemImage: "bubble.left").font(.system(size: 12, weight: .medium)) }.buttonStyle(.bordered).padding(.top, 5)
        }.padding(.vertical, 5)
    }
    @ViewBuilder private var fullDigest: some View {
        ForEach(Array(paper.sections.enumerated()), id: \.offset) { index, section in
            if !MainPaperFormat.isPaperInformation(section.heading) {
                Divider().padding(.top, index == 0 ? 8 : 18).padding(.bottom, 12)
                PaperSectionView(paperID: paper.id, index: index, section: section, language: language)
                if section.heading.hasSuffix("Background") { glossary }
            }
        }
        if !paper.sections.contains(where: { $0.heading.hasSuffix("Background") }) { glossary }
    }
    @ViewBuilder var glossary: some View {
        let entries = model.jargon(for: paper)
        let fieldEntries = FieldGlossary.entries(in: paper.field, language: language, excluding: entries)
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(language.glossaryTitle).font(.headline)
                glossaryEntries(entries)
            }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(leafGreen.opacity(0.055)).cornerRadius(9)
        }
        if !fieldEntries.isEmpty {
            ReaderDisclosure(title: language.fieldGlossaryTitle, language: language) {
                VStack(alignment: .leading, spacing: 10) {
                    glossaryEntries(fieldEntries)
                }.padding(.horizontal, 12).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func glossaryEntries(_ entries: [JargonEntry]) -> some View {
        ForEach(entries) { entry in
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.term).font(.system(size: model.fontSize, weight: .semibold))
                Text(entry.explanation).font(.system(size: model.fontSize)).textSelection(.enabled)
            }
        }
    }

}

struct PaperSectionView: View {
    @EnvironmentObject var model: AppModel
    let paperID: String
    let index: Int
    let section: PaperSection
    var language: SummaryLanguage = .english
    private var key: String { HighlightKey.section(paperID: paperID, index: index) }
    private var selected: Set<String> { model.highlightedSentences(in: key) }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Text(language.displayHeading(section.heading)).font(.system(size: max(18, model.fontSize + 1), weight: .bold)).foregroundColor(.primary).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 14)
                HStack(spacing: 5) {
                    Image(systemName: "highlighter").foregroundColor(selected.isEmpty ? .secondary : .orange)
                    Text(selected.isEmpty ? "Select text, then right-click" : "\(selected.count) highlighted").font(.caption2).foregroundColor(.secondary)
                }.help("Select any sentence or phrase, then right-click and choose Highlight Selection or Explain Jargon")
            }
            if section.heading.localizedCaseInsensitiveContains("figure") || section.heading.localizedCaseInsensitiveContains("result blocks") {
                ReaderDisclosure(title: ReadingCopy("Detailed evidence", "详细证据", "Evidencia detallada").text(in: language),
                                 language: language) {
                    MarkdownText(text: section.body, size: model.fontSize, highlights: selected, onToggleHighlight: { model.toggleSentenceHighlight($0, in: key) }, onExplainJargon: { value in Task { await model.explainJargon(value, paperID: paperID) } }).padding(.horizontal, 12)
                }
            } else {
                MarkdownText(text: section.body, size: model.fontSize, highlights: selected, onToggleHighlight: { model.toggleSentenceHighlight($0, in: key) }, onExplainJargon: { value in Task { await model.explainJargon(value, paperID: paperID) } })
            }
        }.padding(.bottom, 8)
    }
}

struct MarkdownText: View {
    let text: String
    var size: Double = 16
    var highlights: Set<String> = []
    var onToggleHighlight: ((String) -> Void)? = nil
    var onExplainJargon: ((String) -> Void)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(ReadingLayout.blocks(text).enumerated()), id: \.offset) { _, block in
                if block.kind == "rule" { Divider().padding(.vertical, 8) }
                else if block.kind == "heading" {
                    renderedText(block.text, size: size + 2, bold: true).padding(.top, 10)
                } else if block.kind == "bullet" {
                    HStack(alignment: .top, spacing: 10) {
                        Text(block.marker).foregroundColor(leafGreen).font(.system(size: size, weight: .medium)).frame(minWidth: 10)
                        renderedText(block.text, size: size)
                    }.padding(.leading, CGFloat(min(block.indent, 3)) * 12)
                } else {
                    renderedText(block.text, size: size)
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.openURL, OpenURLAction { url in
            guard ["https", "http"].contains(url.scheme?.lowercased() ?? "") else { return .discarded }
            NSWorkspace.shared.open(url); return .handled
        })
    }
    @ViewBuilder func renderedText(_ value: String, size: Double, bold: Bool = false) -> some View {
        if let onToggleHighlight {
            SelectableHighlightText(attributedText: appKitInline(value, size: size, bold: bold), highlights: highlights, onToggleHighlight: onToggleHighlight, onExplainJargon: onExplainJargon)
                .frame(maxWidth: .infinity).fixedSize(horizontal: false, vertical: true)
        } else {
            Text(inline(value)).font(.system(size: size, weight: bold ? .bold : .regular)).lineSpacing(7).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
    }
    func inline(_ value: String) -> AttributedString {
        (try? AttributedString(markdown: value, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(value)
    }
    func appKitInline(_ value: String, size: Double, bold: Bool) -> NSAttributedString {
        let parsed = inline(value)
        let converted = (try? NSAttributedString(parsed, including: \.appKit)) ?? NSAttributedString(string: String(parsed.characters))
        let result = NSMutableAttributedString(attributedString: converted)
        let range = NSRange(location: 0, length: result.length)
        result.addAttribute(.font, value: NSFont.systemFont(ofSize: size, weight: bold ? .bold : .regular), range: range)
        let paragraph = NSMutableParagraphStyle(); paragraph.lineSpacing = 7
        result.addAttribute(.paragraphStyle, value: paragraph, range: range)
        return result
    }
}

struct ChatView: View {
    @EnvironmentObject var model: AppModel
    @State private var draft = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack { Image(systemName: "bubble.left.and.bubble.right").foregroundColor(leafGreen); Text("Ask about the paper").font(.system(size: 14, weight: .semibold)); Spacer() }.padding(20)
            Picker("Answer with", selection: $model.followUpEngine) { ForEach(FollowUpEngine.allCases, id: \.self) { Text($0 == .codex ? "Codex · online" : "LM Studio · local").tag($0) } }.pickerStyle(.segmented).padding(.horizontal, 18).padding(.bottom, 12).disabled(model.busy).onChange(of: model.followUpEngine) { _ in model.followUpEngineChanged() }
            if let digest = model.selectedIssue {
                Picker("Paper", selection: Binding(get: { model.selectedPaper?.id ?? "" }, set: { model.selectPaper($0) })) { ForEach(digest.papers) { p in Text(p.title).tag(p.id) } }.labelsHidden().padding(.horizontal, 18).padding(.bottom, 14)
            }
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        if model.messages.isEmpty {
                            VStack(alignment: .leading, spacing: 17) {
                                Image(systemName: "text.bubble").font(.system(size: 30, weight: .ultraLight)).foregroundColor(leafGreen).padding(.top, 18)
                                Text("Take the paper further.").font(.system(size: 23, design: .serif))
                                Text("Unpack an experiment, challenge a claim, or connect an idea to your work. This discussion stays with the selected paper.").font(.system(size: 13)).foregroundColor(.secondary).lineSpacing(5)
                                ForEach(["What is the strongest causal evidence?", "Explain the experimental logic.", "What would you test next?"], id: \.self) { q in
                                    Button { draft = q } label: { HStack { Text(q).multilineTextAlignment(.leading); Spacer(); Image(systemName: "arrow.up.left") }.font(.system(size: 12)).padding(11).background(leafGreen.opacity(0.05)).cornerRadius(7) }.buttonStyle(.plain)
                                }
                            }
                        }
                        ForEach(model.messages) { m in
                            VStack(alignment: .leading, spacing: 9) {
                                Text(m.role == "user" ? "YOU" : (m.provider ?? "BIODESK").uppercased()).font(.system(size: 9, weight: .semibold)).tracking(1.3).foregroundColor(m.role == "user" ? .secondary : leafGreen)
                                MarkdownText(text: m.text, size: 14)
                            }.padding(m.role == "user" ? 12 : 0).background(m.role == "user" ? Color.primary.opacity(0.035) : .clear).cornerRadius(9).id(m.id)
                        }
                        if model.busy { Label("Working…", systemImage: "ellipsis.bubble").font(.callout).foregroundColor(.secondary) }
                    }.padding(20)
                }.onChange(of: model.messages.count) { _ in if let last = model.messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } } }
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                TextEditor(text: $draft).font(.system(size: 14)).scrollContentBackground(.hidden).frame(height: 75).padding(5).background(Color.primary.opacity(0.03)).cornerRadius(7).overlay(alignment: .topLeading) { if draft.isEmpty { Text("Ask a follow-up…").font(.system(size: 14)).foregroundColor(.secondary).padding(10).allowsHitTesting(false) } }
                HStack {
                    Text(model.followUpEngine == .codex ? "Codex · can verify online sources" : (model.lmStudioModel.isEmpty ? "Choose an LM Studio model in Settings" : "\(model.lmStudioModel) · no web access")).font(.system(size: 10)).foregroundColor(.secondary)
                    Spacer()
                    Button { let q = draft; if model.canAsk { draft = "" }; Task { await model.ask(q) } } label: { Image(systemName: "arrow.up").fontWeight(.semibold).frame(width: 22, height: 22) }.buttonStyle(.borderedProminent).keyboardShortcut(.return, modifiers: .command).disabled(model.busy || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.selectedPaper == nil).help("Send (⌘ Return)")
                }
            }.padding(16)
        }.background(Color(nsColor: .controlBackgroundColor))
    }
}

struct ResearchInterestsControls: View {
    @EnvironmentObject var model: AppModel
    private let columns = [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)]

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Research interests").font(.system(size: 15, weight: .semibold))
                Spacer()
                Button("Clear all") { model.updateResearchInterests(ResearchInterests()) }
                    .disabled(!model.researchInterests.isActive)
            }
            Text("Choose any fields you want to follow. Specific topics receive extra priority in the daily Codex search. Leave everything empty for a broad biology digest.").font(.callout).foregroundColor(.secondary)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(ResearchField.allCases) { field in
                    Toggle(field.rawValue, isOn: Binding(
                        get: { model.researchInterests.fields.contains(field) },
                        set: { selected in
                            var interests = model.researchInterests
                            if selected { interests.fields.insert(field) }
                            else { interests.fields.remove(field) }
                            model.updateResearchInterests(interests)
                        }
                    )).toggleStyle(.checkbox).font(.callout)
                }
            }
            Text("Specific topics or other fields").font(.system(size: 13, weight: .medium))
            TextField("e.g. cell-free expression, CRISPR, RNA methylation", text: Binding(
                get: { model.researchInterests.customTopics },
                set: { value in
                    var interests = model.researchInterests
                    interests.customTopics = value
                    model.updateResearchInterests(interests)
                }
            ), axis: .vertical).lineLimit(2...4).textFieldStyle(.roundedBorder)
            Text("Separate topics with commas or new lines. Preferences save locally and are supplied to Codex for future daily issues. The archive filter matches saved paper metadata and topic keywords.").font(.caption).foregroundColor(.secondary)
        }
    }
}

struct ResearchInterestsSheet: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ResearchInterestsControls()
            Divider()
            HStack {
                Text(model.researchInterests.isActive ? "Personalized daily recommendations" : "Broad biology digest").font(.callout).foregroundColor(.secondary)
                Spacer()
                Button("Done") { model.showResearchInterests = false }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
        }.padding(26).frame(width: 620)
    }
}

struct PreferencesView: View {
    @EnvironmentObject var model: AppModel
    @State private var login = SMAppService.mainApp.status == .enabled
    @State private var notice = ""
    @State private var showStyle = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Text("Paperase settings").font(.system(size: 27, design: .serif))
                    Spacer()
                    Button("Done") { model.savePreferences(); model.showSettings = false }
                }
                digestSettings
                styleSettings
                readingSettings
                followUpSettings
                displaySettings
            }.padding(28)
        }.frame(width: 680, height: 780)
        .task {
            await model.checkCodexConnection()
            if model.followUpEngine == .lmStudio { await model.refreshModels() }
        }
        .sheet(isPresented: $showStyle) { DigestStyleConversationView().environmentObject(model) }
    }
    private var digestSettings: some View {
        VStack(alignment: .leading, spacing: 14) {
            Divider()
            Text("1 · Daily digest").font(.system(size: 18, weight: .semibold)).foregroundColor(leafGreen)
            Text("Connect to Codex").font(.system(size: 14, weight: .semibold))
            Text(model.codexConnectionStatus).font(.callout).foregroundColor(model.codexConnectionStatus.hasPrefix("Connected to Codex") ? leafGreen : .secondary)
            HStack {
                Button("Connect Codex") { Task { await model.checkCodexConnection(login: true, readyCheck: true) } }.buttonStyle(.borderedProminent)
                Button("Check connection") { Task { await model.checkCodexConnection(readyCheck: true) } }
                if model.checkingCodex { ProgressView().controlSize(.small) }
            }.disabled(model.checkingCodex || model.busy)
            Text("Sign in with your own Codex account. Paperase uses this connection for every daily issue; it never reads or stores your login credentials.").font(.callout).foregroundColor(.secondary)
            Picker("Summary language", selection: $model.summaryLanguage) {
                ForEach(SummaryLanguage.allCases) { language in Text(language.label).tag(language) }
            }.onChange(of: model.summaryLanguage) { _ in model.savePreferences() }.disabled(model.busy)
            ResearchInterestsControls()
                .padding(14).background(leafGreen.opacity(0.055)).cornerRadius(8)
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Generate automatically", isOn: $model.automatic).onChange(of: model.automatic) { _ in model.savePreferences() }
                VStack(alignment: .leading, spacing: 10) {
                    DatePicker("Summary time", selection: scheduleTime, displayedComponents: .hourAndMinute)
                    Text("Summary days").font(.callout).foregroundColor(.secondary)
                    HStack(spacing: 7) {
                        ForEach(1...7, id: \.self) { day in
                            Button(shortWeekday(day)) {
                                if model.scheduleWeekdays.contains(day) {
                                    if model.scheduleWeekdays.count > 1 { model.scheduleWeekdays.remove(day) }
                                } else { model.scheduleWeekdays.insert(day) }
                                model.savePreferences()
                            }.buttonStyle(.bordered).tint(model.scheduleWeekdays.contains(day) ? leafGreen : .secondary)
                        }
                    }
                    Text(model.digestSchedule.label()).font(.caption).foregroundColor(.secondary)
                }.disabled(!model.automatic)
                Text("When Paperase stays open in the menu bar, it catches up after your Mac wakes. Closing the window leaves it running.").font(.callout).foregroundColor(.secondary)
            }
            Group {
                Toggle("Open Paperase at login", isOn: $login).onChange(of: login) { enabled in
                    do { if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                    catch { notice = "Could not change login startup. Add Paperase in System Settings → General → Login Items." }
                }
                DisclosureGroup("Advanced Codex options") {
                    VStack(alignment: .leading, spacing: 10) {
                        TextField("Codex model (blank = account default)", text: $model.codexModel).onChange(of: model.codexModel) { _ in model.savePreferences() }
                        Button("Choose Codex executable…") { model.chooseCodex() }
                    }.padding(.top, 10)
                }.disabled(model.busy)
            }
        }
    }
    private var styleSettings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            Text("Digest Style").font(.system(size: 18, weight: .semibold)).foregroundColor(leafGreen)
            Text("Customize the tone, structure, and wording of future digests. Review suggestions before applying them.")
                .font(.callout).foregroundColor(.secondary)
            Button("Customize digest style…") { showStyle = true }
        }
    }
    private var readingSettings: some View {
        let language = model.summaryLanguage
        return VStack(alignment: .leading, spacing: 12) {
            Divider()
            Text(ReadingCopy("Reading Experience", "阅读体验", "Experiencia de lectura").text(in: language))
                .font(.system(size: 18, weight: .semibold)).foregroundColor(leafGreen)
            Picker(ReadingCopy("Default reading mode", "默认阅读模式", "Modo de lectura predeterminado").text(in: language), selection: Binding(
                get: { model.readingExperience.defaultMode },
                set: { model.setDefaultReadingMode($0) }
            )) {
                ForEach(PaperReadingMode.allCases) { mode in
                    Text(mode.label.text(in: language)).tag(mode)
                }
            }.pickerStyle(.menu)
            Text(ReadingCopy("Guided explains each part in order. Focused shows key excerpts. You can switch views for any paper.",
                             "引导阅读按顺序解释论文各部分，重点速读展示关键摘录。每篇论文都可独立切换。",
                             "La lectura guiada explica cada parte en orden. La enfocada muestra extractos clave. Puedes cambiar la vista de cada artículo.").text(in: language))
                .font(.callout).foregroundColor(.secondary)
        }
    }
    private var scheduleTime: Binding<Date> {
        Binding {
            Calendar.current.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: model.scheduleHour, minute: model.scheduleMinute)) ?? Date()
        } set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            model.scheduleHour = components.hour ?? 9
            model.scheduleMinute = components.minute ?? 0
            model.savePreferences()
        }
    }
    private func shortWeekday(_ day: Int) -> String {
        [1: "Sun", 2: "Mon", 3: "Tue", 4: "Wed", 5: "Thu", 6: "Fri", 7: "Sat"][day] ?? "?"
    }
    private var followUpSettings: some View {
        VStack(alignment: .leading, spacing: 14) {
            Divider()
            Text("2 · Follow-up questions").font(.system(size: 18, weight: .semibold)).foregroundColor(leafGreen)
            Picker("Answer with", selection: $model.followUpEngine) {
                ForEach(FollowUpEngine.allCases, id: \.self) { Text($0 == .codex ? "Codex · online" : "LM Studio · local").tag($0) }
            }.pickerStyle(.segmented).onChange(of: model.followUpEngine) { _ in model.followUpEngineChanged() }.disabled(model.busy)
            Text(model.followUpEngine == .codex ? "Codex receives the selected paper notes and recent discussion, and can verify sources online." : "Open LM Studio, start its local server in Developer, and choose a chat model. Keep LM Link disabled for on-device inference.").font(.callout).foregroundColor(.secondary)
            if model.followUpEngine == .lmStudio {
                HStack {
                    Picker("Local model", selection: $model.lmStudioModel) {
                        Text("Choose a model").tag("")
                        ForEach(Array(Set(model.localModels + (model.lmStudioModel.isEmpty ? [] : [model.lmStudioModel]))).sorted(), id: \.self) { Text($0).tag($0) }
                    }.onChange(of: model.lmStudioModel) { _ in model.savePreferences() }
                    Button(model.loadingModels ? "Loading…" : "Refresh models") { Task { await model.refreshModels() } }.disabled(model.loadingModels)
                }.disabled(model.busy)
                DisclosureGroup("Advanced LM Studio address") {
                    TextField("Local server address", text: $model.lmStudioHost).onChange(of: model.lmStudioHost) { _ in model.savePreferences() }.padding(.top, 10)
                }.disabled(model.busy)
            }
            Button("Test follow-up engine") { Task { await model.testConnection(); notice = model.error?.summary ?? model.status } }.disabled(!model.canAsk || model.busy)
            if !notice.isEmpty { Text(notice).font(.caption).foregroundColor(.secondary).textSelection(.enabled) }
        }
    }
    private var displaySettings: some View {
        VStack(alignment: .leading, spacing: 14) {
            Divider()
            Text("Reading and library").font(.system(size: 15, weight: .semibold)).foregroundColor(leafGreen)
            HStack { Text("Appearance"); Spacer(); Picker("Appearance", selection: $model.appearance) { ForEach(["System", "Light", "Dark"], id: \.self) { Text($0).tag($0) } }.labelsHidden().frame(width: 170).onChange(of: model.appearance) { _ in model.savePreferences() } }
            HStack { Text("Reading size"); Slider(value: $model.fontSize, in: 13...23, step: 1); Text("\(Int(model.fontSize)) pt") }.onChange(of: model.fontSize) { _ in model.savePreferences() }
            Text("Pinch with two fingers over the paper to zoom only the reading pane.").font(.caption).foregroundColor(.secondary)
            HStack {
                Button("Open library folder") { if let u = model.library?.root { NSWorkspace.shared.open(u) } }
                Spacer()
                Text("Paperase " + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")).font(.caption).foregroundColor(.secondary)
            }
            if !notice.isEmpty { Text(notice).font(.caption).foregroundColor(.secondary) }
        }
    }
}

struct ErrorReportView: View {
    let report: ErrorReport
    var dismiss: () -> Void
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(report.code).font(.system(size: 11, weight: .bold, design: .monospaced)).padding(.horizontal, 7).padding(.vertical, 3).background(Color.orange.opacity(0.16)).cornerRadius(5)
                    Text(report.title).font(.system(size: 13, weight: .semibold))
                }
                Text(report.message).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Fix workflow").font(.system(size: 11, weight: .semibold)).foregroundColor(.secondary)
                    ForEach(Array(report.workflow.enumerated()), id: \.offset) { index, step in
                        Text("\(index + 1). \(step)").fixedSize(horizontal: false, vertical: true)
                    }
                }.font(.system(size: 12))
            }.frame(maxWidth: .infinity, alignment: .leading)
            Button(action: dismiss) { Image(systemName: "xmark") }.buttonStyle(.plain)
        }.font(.callout).padding(12).background(Color.orange.opacity(0.1))
    }
}
