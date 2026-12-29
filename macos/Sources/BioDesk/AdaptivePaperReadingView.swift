import SwiftUI

struct PaperReadingModePicker: View {
    @EnvironmentObject var model: AppModel
    let paperID: String
    let language: SummaryLanguage

    var body: some View {
        let label = ReadingCopy("Reading view", "阅读视图", "Vista de lectura").text(in: language)
        let selected = model.readingExperience.mode(for: paperID)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label).font(.caption.weight(.medium)).foregroundColor(.secondary)
                Spacer(minLength: 4)
                if model.readingExperience.paperModes[paperID] != nil {
                    Button(ReadingCopy("Use default", "恢复默认", "Usar el valor predeterminado").text(in: language)) {
                        model.setReadingMode(nil, for: paperID)
                    }.buttonStyle(.link).font(.caption)
                }
            }
            Picker(label, selection: Binding(
                get: { selected },
                set: { model.setReadingMode($0, for: paperID) }
            )) {
                ForEach(PaperReadingMode.allCases) { mode in
                    Text(mode.label.text(in: language)).tag(mode)
                }
            }.pickerStyle(.segmented).labelsHidden().accessibilityLabel(Text(label))
        }.frame(maxWidth: 390, alignment: .leading)
    }
}

struct AdaptivePaperReadingView: View {
    @EnvironmentObject var model: AppModel
    let paper: Paper
    let language: SummaryLanguage
    let mode: PaperReadingMode
    let imported: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 7) {
                Text(mode == .guided
                     ? text("Guided walkthrough", "引导式导读", "Guía de lectura")
                     : text("Focused reading", "重点速读", "Lectura enfocada"))
                    .font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                if mode == .guided {
                    Text(text("Start with the big picture, then follow the experiment and its findings. Open the supporting notes whenever you want more detail.",
                              "先了解论文的整体思路，再看实验和发现。想了解更多细节时，可以展开支持笔记。",
                              "Empieza por la idea general y sigue el experimento y sus hallazgos. Abre las notas de apoyo cuando quieras más detalles."))
                        .font(.callout).foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Label(sourceLabel, systemImage: "doc.text")
                    .font(.caption.weight(.medium)).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if mode == .guided { guided }
            else { focused }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(leafGreen.opacity(0.055)).cornerRadius(10)
    }

    private func text(_ english: String, _ chinese: String, _ spanish: String) -> String {
        ReadingCopy(english, chinese, spanish).text(in: language)
    }

    private var sourceLabel: String {
        if imported {
            return text("Source: imported digest · provenance unverified",
                        "来源：导入的摘要 · 出处未经核实",
                        "Fuente: resumen importado · procedencia sin verificar")
        }
        return text("Source: saved digest · AI-generated notes",
                    "来源：已保存的摘要 · AI 生成的笔记",
                    "Fuente: resumen guardado · notas generadas por IA")
    }

    @ViewBuilder private var focused: some View {
        if FocusedReadingCard.allCases.flatMap(\.topics).contains(where: { $0.section(in: paper) != nil }) {
            ForEach(FocusedReadingCard.allCases) { card in
                let notes = card.topics.compactMap { $0.section(in: paper) }
                VStack(alignment: .leading, spacing: 9) {
                    Text(card.label.text(in: language)).font(.headline).accessibilityAddTraits(.isHeader)
                    if let excerpt = notes.first(where: { !$0.excerpt.isEmpty })?.excerpt {
                        Text(excerpt).font(.system(size: model.fontSize)).textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if notes.isEmpty {
                        Text(missingNotes).font(.callout).foregroundColor(.secondary)
                    }
                    if !notes.isEmpty {
                        noteDisclosure(notes, title: card == .finding
                            ? text("Evidence and methods", "证据与方法", "Evidencia y métodos")
                            : text("Saved sections", "已保存的章节", "Secciones guardadas"))
                    }
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(nsColor: .textBackgroundColor)).cornerRadius(8)
            }
        } else {
            Text(text("The saved digest has no matching sections for this view. Choose Full digest to read the available notes.",
                      "已保存的摘要没有对应章节。可切换到完整摘要查看已有笔记。",
                      "El resumen guardado no contiene secciones para esta vista. Elige Resumen completo para leer las notas disponibles."))
                .font(.callout).foregroundColor(.secondary)
        }
    }

    @ViewBuilder private var guided: some View {
        let cards = GuidedReadingCard.allCases.filter { $0.context(in: paper) != nil }
        if cards.isEmpty {
            Text(text("This saved digest has too little detail for a walkthrough. Switch to Full digest to read the available notes.",
                      "这份已保存的摘要缺少导读所需的细节。可切换到完整摘要查看现有笔记。",
                      "Este resumen no ofrece suficiente detalle para una guía. Cambia a Resumen completo para leer las notas disponibles."))
                .font(.callout).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
        } else {
            let entries = model.jargon(for: paper)
            let glossary = entries + FieldGlossary.entries(in: paper.field, language: language, excluding: entries)
            let terms = GuidedReadingCard.keyTerms(for: cards.compactMap { $0.context(in: paper) }, from: glossary)
            if !terms.isEmpty { usefulTerms(terms) }
            ForEach(cards) { card in
                if let excerpt = card.context(in: paper) { guidedCard(card, excerpt: excerpt) }
            }
            if cards.count < GuidedReadingCard.allCases.count {
                Text(text("This walkthrough covers the parts available in the saved digest.",
                          "这份导读涵盖已保存摘要中有内容的部分。",
                          "Esta guía cubre las partes disponibles en el resumen guardado."))
                    .font(.caption).foregroundColor(.secondary)
            }
        }
    }

    private func guidedCard(_ card: GuidedReadingCard, excerpt: String) -> some View {
        let notes = card.sections(in: paper)
        return VStack(alignment: .leading, spacing: 10) {
            Text(card.title.text(in: language))
                .font(.system(size: max(18, model.fontSize + 2), weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text(card.introduction.text(in: language))
                .font(.system(size: model.fontSize)).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 5) {
                Text(text("From the saved digest", "摘自已保存的摘要", "Del resumen guardado"))
                    .font(.caption.weight(.semibold)).foregroundColor(leafGreen)
                Text(excerpt).font(.system(size: model.fontSize)).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !notes.isEmpty {
                noteDisclosure(notes, title: text("Supporting notes", "支持笔记", "Notas de apoyo"))
            }
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .textBackgroundColor)).cornerRadius(8)
    }

    private func usefulTerms(_ terms: [JargonEntry]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(text("A few useful terms", "几个有用的术语", "Algunos términos útiles"), systemImage: "book")
                .font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(terms) { entry in
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.term).font(.callout.weight(.semibold))
                    Text(entry.explanation).font(.system(size: model.fontSize))
                        .foregroundColor(.secondary).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .textBackgroundColor)).cornerRadius(8)
    }

    private var missingNotes: String {
        text("This information is missing from the saved digest. Check the original paper.",
             "保存的摘要缺少这部分信息。请查阅原论文。",
             "Esta información no figura en el resumen guardado. Consulta el artículo original.")
    }

    private func noteDisclosure(_ notes: [SavedReadingSection], title: String) -> some View {
        ReaderDisclosure(title: title, language: language) {
            ForEach(notes) { note in
                PaperSectionView(paperID: paper.id, index: note.index, section: note.section, language: language)
            }
        }.padding(.top, 3)
    }
}

struct ReaderDisclosure<Content: View>: View {
    @EnvironmentObject var model: AppModel
    @State private var isExpanded = false
    @State private var isHovered = false

    let title: String
    let language: SummaryLanguage
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                isExpanded.toggle()
            } label: {
                HStack(spacing: 12) {
                    Text(title)
                        .font(.system(size: model.fontSize))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: model.fontSize * 0.8, weight: .semibold))
                        .frame(width: model.fontSize)
                        .foregroundColor(.secondary)
                        .accessibilityHidden(true)
                }
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(minHeight: 44)
                .background(leafGreen.opacity(isHovered ? 0.16 : 0.07), in: RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(leafGreen.opacity(0.25))
                        .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .accessibilityLabel(Text(title))
            .accessibilityValue(Text(expansionState))

            if isExpanded { content() }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var expansionState: String {
        let copy = isExpanded
            ? ReadingCopy("Expanded", "已展开", "Expandido")
            : ReadingCopy("Collapsed", "已折叠", "Contraído")
        return copy.text(in: language)
    }
}
