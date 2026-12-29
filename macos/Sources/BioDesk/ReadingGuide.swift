import Foundation

struct ReadingCopy {
    let english: String
    let chinese: String
    let spanish: String

    init(_ english: String, _ chinese: String, _ spanish: String) {
        self.english = english
        self.chinese = chinese
        self.spanish = spanish
    }

    func text(in language: SummaryLanguage) -> String {
        switch language {
        case .english: return english
        case .chinese: return chinese
        case .spanish: return spanish
        }
    }
}

enum PaperReadingMode: String, CaseIterable, Codable, Identifiable {
    case guided, focused, fullDigest

    var id: Self { self }
    var label: ReadingCopy {
        switch self {
        case .fullDigest: return .init("Full digest", "完整摘要", "Resumen completo")
        case .guided: return .init("Guided", "引导阅读", "Lectura guiada")
        case .focused: return .init("Focused", "重点速读", "Lectura enfocada")
        }
    }
}

struct ReadingExperience: Codable, Equatable {
    var version = 1
    var defaultMode: PaperReadingMode = .fullDigest
    var paperModes: [String: PaperReadingMode] = [:]

    func mode(for paperID: String) -> PaperReadingMode {
        paperModes[paperID] ?? defaultMode
    }
}

enum ReadingTopic: Int {
    case background = 0, known = 1, gap = 2, methods = 4, finding = 5
    case evidence = 6, importance = 7, limitations = 9, nextTests = 10

    func section(in paper: Paper) -> SavedReadingSection? {
        let names = SummaryLanguage.allCases.map { $0.headings[rawValue] }
        return paper.sections.enumerated().first { _, section in
            let title = section.heading
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "^[0-9]+[.)．]\\s*", with: "", options: .regularExpression)
            return names.contains { $0.caseInsensitiveCompare(title) == .orderedSame }
        }.map { SavedReadingSection(index: $0.offset, section: $0.element) }
    }
}

struct SavedReadingSection: Identifiable {
    var id: Int { index }
    let index: Int
    let section: PaperSection

    var excerpt: String {
        let blocks = ReadingLayout.blocks(section.body)
        guard let block = blocks.first(where: { $0.kind == "body" || $0.kind == "bullet" }) else { return "" }
        let parsed = try? AttributedString(markdown: block.text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))
        let plain = parsed.map { String($0.characters) } ?? block.text
        let clean = plain.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let sentences = SentenceHighlights.sentences(clean)
        let snippet = sentences.prefix(2).joined(separator: " ")
        let text = snippet.isEmpty ? clean : snippet
        if text.count <= 360 { return text }
        return String(text.prefix(360)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}

enum FocusedReadingCard: CaseIterable, Identifiable {
    case known, gap, finding, importance, uncertainty

    var id: Self { self }
    var label: ReadingCopy {
        switch self {
        case .known: return .init("Already known", "已有发现", "Qué se sabía")
        case .gap: return .init("Still unknown", "尚未解决的问题", "Qué faltaba saber")
        case .finding: return .init("What this paper found", "这篇论文的发现", "Qué encontró el estudio")
        case .importance: return .init("Why it matters", "为什么重要", "Por qué importa")
        case .uncertainty: return .init("Evidence and remaining uncertainty", "证据与仍存的不确定性", "Evidencia e incertidumbre")
        }
    }

    var topics: [ReadingTopic] {
        switch self {
        case .known: return [.known]
        case .gap: return [.gap]
        case .finding: return [.finding, .evidence, .methods]
        case .importance: return [.importance]
        case .uncertainty: return [.limitations, .nextTests]
        }
    }
}

enum GuidedReadingCard: CaseIterable, Identifiable {
    case bigPicture, experiment, result, meaning, limits

    var id: Self { self }

    var title: ReadingCopy {
        switch self {
        case .bigPicture: return .init("The big picture", "这篇论文讲什么", "La idea general")
        case .experiment: return .init("What the researchers did", "研究者做了什么", "Qué hicieron los investigadores")
        case .result: return .init("What they found", "他们发现了什么", "Qué encontraron")
        case .meaning: return .init("Why the finding matters", "这项发现为什么重要", "Por qué importa el hallazgo")
        case .limits: return .init("What the result can tell us", "这项结果能说明什么", "Hasta dónde llega el resultado")
        }
    }

    var introduction: ReadingCopy {
        switch self {
        case .bigPicture:
            return .init(
                "A study starts with something scientists still don’t understand. That gap is the reason for the experiment.",
                "研究通常从科学家还不了解的问题开始。这个知识空白就是做实验的原因。",
                "Un estudio suele empezar con algo que aún no se entiende. Ese vacío explica por qué se hizo el experimento."
            )
        case .experiment:
            return .init(
                "An experiment usually compares two or more conditions. A control is a condition the researchers use as a reference, and a readout is what they measure in each group.",
                "实验通常会比较两种或多种条件。对照是用于比较的参考条件，读出指标是各组实际测量的结果。",
                "Un experimento suele comparar dos o más condiciones. Un control sirve como referencia y una lectura es lo que se mide en cada grupo."
            )
        case .result:
            return .init(
                "The result is the pattern in the measurements. It helps to keep what changed separate from the researchers’ explanation of why it changed.",
                "结果是测量中观察到的规律。哪些东西发生了变化，与研究者如何解释这些变化，是两个不同的问题。",
                "El resultado es el patrón que aparece en las mediciones. Lo que cambió y la explicación de por qué cambió son cosas distintas."
            )
        case .meaning:
            return .init(
                "A finding matters when it changes what researchers think or gives them a better way to study the problem. That implication comes from the result and the authors’ interpretation of it.",
                "如果一项发现改变了研究者的理解，或提供了更好的研究方法，它就有意义。这种意义来自实验结果以及作者对结果的解释。",
                "Un hallazgo importa cuando cambia lo que pensamos o aporta una mejor forma de estudiar el problema. Su relevancia depende del resultado y de cómo lo interpretan los autores."
            )
        case .limits:
            return .init(
                "Evidence applies most directly to the organisms and conditions the researchers studied. A limitation tells you where another experiment would be needed.",
                "证据最直接适用于研究者实际考察的生物与实验条件。局限说明了哪些地方还需要进一步实验。",
                "La evidencia se aplica sobre todo a los organismos y las condiciones del estudio. Una limitación indica dónde haría falta otro experimento."
            )
        }
    }

    var topics: [ReadingTopic] {
        switch self {
        case .bigPicture: return [.gap, .background, .known]
        case .experiment: return [.methods]
        case .result: return [.finding, .evidence]
        case .meaning: return [.importance]
        case .limits: return [.limitations, .nextTests]
        }
    }

    func sections(in paper: Paper) -> [SavedReadingSection] {
        topics.compactMap { $0.section(in: paper) }
    }

    func context(in paper: Paper) -> String? {
        if let excerpt = sections(in: paper).map(\.excerpt).first(where: { !$0.isEmpty }) { return excerpt }
        // The structured methods field remains useful for older or shorter digests.
        guard self == .experiment else { return nil }
        let methods = paper.methods.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !methods.isEmpty else { return nil }
        return methods.count > 360 ? String(methods.prefix(360)) + "…" : methods
    }

    static func keyTerms(for contexts: [String], from glossary: [JargonEntry]) -> [JargonEntry] {
        let combined = ResearchInterests.normalized(contexts.joined(separator: " "))
        return Array(glossary.filter { entry in
            let key = ResearchInterests.normalized(entry.term)
            guard !key.isEmpty else { return false }
            // Chinese passages need phrase matching because words are not separated by spaces.
            if key.unicodeScalars.contains(where: { (0x3400...0x9FFF).contains($0.value) }) {
                return combined.contains(key)
            }
            return (" " + combined + " ").contains(" " + key + " ")
        }.prefix(3))
    }
}
