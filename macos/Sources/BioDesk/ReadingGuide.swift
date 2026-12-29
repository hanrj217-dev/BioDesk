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
    case fullDigest, guided, focused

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
    var guidePositions: [String: PaperGuideStep] = [:]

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

enum PaperGuideStep: Int, CaseIterable, Codable, Identifiable {
    case question, evidence, comparison, interpretation, teachBack

    var id: Self { self }
    var label: ReadingCopy {
        switch self {
        case .question: return .init("Find the question", "找出研究问题", "Identifica la pregunta")
        case .evidence: return .init("Inspect one figure or table", "读一幅图或一张表", "Examina una figura o tabla")
        case .comparison: return .init("Check the comparison", "检查比较设计", "Comprueba la comparación")
        case .interpretation: return .init("Reason from result to claim", "从结果推到结论", "Pasa del resultado a la afirmación")
        case .teachBack: return .init("Explain it from memory", "合上论文，复述要点", "Explícalo de memoria")
        }
    }

    var instruction: ReadingCopy {
        switch self {
        case .question:
            return .init(
                "This guide is for original research. Start with the abstract and the end of the introduction. What gap are the authors trying to address? Put the question into one sentence.",
                "本引导适用于原创研究。先读摘要和引言末尾。作者试图解决什么知识空白？用一句话写出研究问题。",
                "Esta guía es para investigaciones originales. Empieza por el resumen y el final de la introducción. ¿Qué vacío intentan resolver los autores? Formula la pregunta en una frase."
            )
        case .evidence:
            return .init(
                "Open the original paper and choose one figure or table behind the main claim. Read its caption, axes and units. What was measured, what was compared, and what does each point or bar represent? Describe the pattern you see.",
                "打开原论文，选一幅支撑核心结论的图或一张表。读图注、坐标轴和单位。测量了什么？比较了什么？每个点或柱代表什么？描述你看到的规律。",
                "Abre el artículo original y elige una figura o tabla que sustente la afirmación principal. Lee la leyenda, los ejes y las unidades. ¿Qué se midió y comparó? ¿Qué representa cada punto o barra? Describe el patrón."
            )
        case .comparison:
            return .init(
                "Find the matching Results and Methods. Identify the control or baseline, what counts as one sample, and whether replicates are biological or technical. Check the size of the result and its uncertainty. Record whichever details you could not find.",
                "找到对应的结果与方法。确认对照或基线、一个样本指什么，以及重复是生物学还是技术重复。检查效应大小和不确定性，记下未找到的信息。",
                "Busca los Resultados y Métodos correspondientes. Identifica el control o la referencia, qué cuenta como muestra y si las réplicas son biológicas o técnicas. Comprueba la magnitud y la incertidumbre. Anota lo que no encuentres."
            )
        case .interpretation:
            return .init(
                "Compare your observation with the authors’ interpretation. What follows directly from the measurement? What depends on a proxy, a causal assumption, or a proposed mechanism? Name one limitation and which part of the claim it constrains.",
                "将你的观察与作者的解释对照。哪些结论直接来自测量？哪些依赖间接指标、因果假设或提出的机制？指出一项局限，并说明它限制哪部分结论。",
                "Compara tu observación con la interpretación de los autores. ¿Qué se desprende directamente de la medición? ¿Qué depende de un indicador indirecto, un supuesto causal o un mecanismo propuesto? Identifica una limitación y qué parte de la afirmación restringe."
            )
        case .teachBack:
            return .init(
                "Put the paper aside and answer the five prompts. Reopen the original to check the details you could not recall.",
                "先合上论文，回答五个问题。再打开原文核对记不清的细节。",
                "Deja el artículo a un lado y responde a las cinco preguntas. Vuelve al original para comprobar los detalles que no recuerdes."
            )
        }
    }

    var topics: [ReadingTopic] {
        switch self {
        case .question: return [.gap, .background]
        case .evidence: return [.finding, .evidence]
        case .comparison: return [.methods, .evidence]
        case .interpretation: return [.limitations, .nextTests]
        case .teachBack: return []
        }
    }
}

enum TeachBackPrompt: CaseIterable, Identifiable {
    case question, evidence, observation, interpretation, uncertainty

    var id: Self { self }
    var label: ReadingCopy {
        switch self {
        case .question: return .init("Question — What did the authors want to know?", "问题：作者想弄清什么？", "Pregunta — ¿Qué querían saber los autores?")
        case .evidence: return .init("Evidence checked — What was measured and compared?", "核对过的证据：测量和比较了什么？", "Evidencia revisada — ¿Qué se midió y comparó?")
        case .observation: return .init("Observation — What pattern did you see and under what conditions?", "观察：在什么条件下看到了什么规律？", "Observación — ¿Qué patrón viste y en qué condiciones?")
        case .interpretation: return .init("Interpretation — Which part of the claim does the evidence support?", "解释：证据支持哪一部分结论？", "Interpretación — ¿Qué parte de la afirmación apoya la evidencia?")
        case .uncertainty: return .init("Uncertainty — What remains unclear, and what would you check next?", "不确定性：什么仍不清楚？接下来要核对什么？", "Incertidumbre — ¿Qué queda por aclarar y qué revisarías después?")
        }
    }
}
