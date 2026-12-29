import SwiftUI

struct PaperReadingModePicker: View {
    @EnvironmentObject var model: AppModel
    let paperID: String
    let language: SummaryLanguage

    var body: some View {
        let label = ReadingCopy("Paper reading mode", "本文阅读模式", "Modo de lectura del artículo").text(in: language)
        Picker(label, selection: Binding(
            get: { model.readingExperience.paperModes[paperID] },
            set: { model.setReadingMode($0, for: paperID) }
        )) {
            Text(defaultLabel).tag(Optional<PaperReadingMode>.none)
            ForEach(PaperReadingMode.allCases) { mode in
                Text(mode.label.text(in: language)).tag(Optional(mode))
            }
        }.pickerStyle(.menu).accessibilityLabel(Text(label)).fixedSize(horizontal: true, vertical: false)
    }

    private var defaultLabel: String {
        let mode = model.readingExperience.defaultMode.label.text(in: language)
        return ReadingCopy("Use default (\(mode))", "使用默认设置（\(mode)）", "Usar el modo predeterminado (\(mode))").text(in: language)
    }
}

struct AdaptivePaperReadingView: View {
    @EnvironmentObject var model: AppModel
    let paper: Paper
    let language: SummaryLanguage
    let mode: PaperReadingMode
    let imported: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(sourceLabel, systemImage: "doc.text")
                .font(.callout.weight(.medium)).foregroundColor(leafGreen)
            Text(text("Use the Original paper link to check figures, captions, and methods.",
                      "可通过原论文链接核对图表、图注与方法。",
                      "Usa el enlace al artículo original para comprobar las figuras, sus leyendas y los métodos."))
                .font(.callout).foregroundColor(.secondary)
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
        Text(text("Focused reading", "重点速读", "Lectura enfocada"))
            .font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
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
                            ? text("Expand evidence and methods", "展开证据与方法", "Ampliar evidencia y métodos")
                            : text("Read saved sections", "阅读已保存的章节", "Leer las secciones guardadas"))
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

    private var guided: some View {
        let step = model.readingExperience.guidePositions[paper.id] ?? .question
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(text("Guided reading", "引导阅读", "Lectura guiada"))
                    .font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                Spacer()
                let number = step.rawValue + 1
                let total = PaperGuideStep.allCases.count
                Text(text("Step \(number) of \(total)", "第 \(number) 步，共 \(total) 步", "Paso \(number) de \(total)"))
                    .font(.caption).foregroundColor(.secondary)
            }
            if step == .question {
                DisclosureGroup(text("Suggested pace", "建议阅读节奏", "Ritmo sugerido")) {
                    Text(text("Try 5 minutes to orient yourself, 15 to follow a claim, and 15 to check the evidence and write a short summary. Go at your own pace.",
                              "可用 5 分钟了解背景、15 分钟追踪一条结论、15 分钟核对证据并写下简短总结。可按自己的节奏进行。",
                              "Prueba con 5 minutos para orientarte, 15 para seguir una afirmación y 15 para comprobar la evidencia y resumirla. Avanza a tu ritmo."))
                        .font(.callout).padding(.top, 6)
                }
            }
            Text(step.label.text(in: language)).font(.headline).accessibilityAddTraits(.isHeader)
            Text(step.instruction.text(in: language))
                .font(.system(size: model.fontSize)).fixedSize(horizontal: false, vertical: true)
            if step == .teachBack {
                teachBack
            } else {
                let notes = step.topics.compactMap { $0.section(in: paper) }
                if notes.isEmpty {
                    Text(missingNotes).font(.callout).foregroundColor(.secondary)
                } else {
                    noteDisclosure(notes, title: text("Show related digest notes", "查看相关摘要笔记", "Ver las notas relacionadas"))
                }
            }
            HStack {
                if let previous = PaperGuideStep(rawValue: step.rawValue - 1) {
                    Button(text("Previous", "上一步", "Anterior")) { model.setGuidePosition(previous, for: paper.id) }
                }
                Spacer()
                if let next = PaperGuideStep(rawValue: step.rawValue + 1) {
                    Button(text("Next step", "下一步", "Siguiente paso")) { model.setGuidePosition(next, for: paper.id) }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private var missingNotes: String {
        text("This information is missing from the saved digest. Check the original paper.",
             "保存的摘要缺少这部分信息。请查阅原论文。",
             "Esta información no figura en el resumen guardado. Consulta el artículo original.")
    }

    private func noteDisclosure(_ notes: [SavedReadingSection], title: String) -> some View {
        DisclosureGroup(title) {
            ForEach(notes) { note in
                PaperSectionView(paperID: paper.id, index: note.index, section: note.section, language: language)
            }
        }.accessibilityLabel(Text(title)).padding(.top, 3)
    }

    private var teachBack: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(text("Your answers stay in this session and clear when Paperase quits.",
                      "答案仅保存在本次会话中，退出 Paperase 后会清除。",
                      "Tus respuestas se mantienen en esta sesión y se borran al cerrar Paperase."))
                .font(.caption).foregroundColor(.secondary)
            ForEach(TeachBackPrompt.allCases) { prompt in
                let label = prompt.label.text(in: language)
                VStack(alignment: .leading, spacing: 4) {
                    Text(label).font(.callout.weight(.semibold))
                    TextField(text("Your answer", "你的答案", "Tu respuesta"), text: Binding(
                        get: { model.teachBackDrafts[paper.id]?[prompt] ?? "" },
                        set: { model.setTeachBackAnswer($0, for: prompt, paperID: paper.id) }
                    ), axis: .vertical)
                    .lineLimit(2...4).textFieldStyle(.roundedBorder).accessibilityLabel(label)
                }
            }
        }
    }
}
