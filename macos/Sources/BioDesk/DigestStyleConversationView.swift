import SwiftUI

struct DigestStyleConversationView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var advice = ""
    @State private var confirmReset = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(model.t("Digest Style")).font(.system(size: 26, design: .serif))
                Spacer()
                Button(model.t("Done")) { dismiss() }
            }
            Text(model.t("Tell Codex how you like to read a digest. Review its suggestion before applying it to future issues."))
                .font(.callout).foregroundColor(.secondary)
            if !model.digestStyle.applied.isEmpty {
                DisclosureGroup(model.t("Active style")) {
                    Text(model.digestStyle.applied).textSelection(.enabled).padding(.top, 5)
                }
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if model.digestStyle.turns.isEmpty {
                            Text(model.t("Try “Use shorter paragraphs and explain unfamiliar assays in plain language.”"))
                                .foregroundColor(.secondary)
                        }
                        ForEach(Array(model.digestStyle.turns.enumerated()), id: \.offset) { _, turn in
                            bubble(model.t("You"), text: turn.advice, isReader: true)
                            bubble("Codex", text: turn.reply, isReader: false)
                        }
                        if let pending = model.digestStyle.pending {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(model.t("Proposed style")).font(.headline)
                                Text(pending).textSelection(.enabled)
                                Button(model.t("Apply style")) { model.applyDigestStyle() }
                                    .buttonStyle(.borderedProminent).disabled(model.busy)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12).background(Color.accentColor.opacity(0.09)).cornerRadius(9)
                        }
                        Color.clear.frame(height: 1).id("style-end")
                    }.padding(12)
                }
                .background(Color.primary.opacity(0.04)).cornerRadius(9)
                .onAppear { proxy.scrollTo("style-end", anchor: .bottom) }
                .onChange(of: model.digestStyle) { _ in proxy.scrollTo("style-end", anchor: .bottom) }
            }
            TextField(model.t("How should the next digest read?"), text: $advice, axis: .vertical)
                .lineLimit(2...4).textFieldStyle(.roundedBorder).disabled(model.proposingStyle)
            HStack {
                if model.proposingStyle {
                    ProgressView().controlSize(.small)
                    Button(model.t("Cancel")) { model.runner.cancel() }
                } else {
                    Button(model.t("Reset style…")) { confirmReset = true }
                        .disabled(model.busy || model.digestStyle == DigestStyle())
                }
                Spacer()
                Button(model.t("Send")) {
                    Task { if await model.proposeDigestStyle(advice) { advice = "" } }
                }.buttonStyle(.borderedProminent).keyboardShortcut(.return, modifiers: .command)
                    .disabled(model.busy || model.checkingCodex || advice.count > DigestStyle.textLimit ||
                              advice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if !model.styleMessage.isEmpty { Text(model.t(model.styleMessage)).font(.caption).textSelection(.enabled) }
        }
        .padding(24).frame(width: 620, height: 600)
        .onAppear { model.loadDigestStyle() }
        .alert(model.t("Reset your style conversation?"), isPresented: $confirmReset) {
            Button(model.t("Reset style"), role: .destructive) { model.resetDigestStyle() }
            Button(model.t("Cancel"), role: .cancel) { }
        } message: { Text(model.t("This clears the saved conversation and its presentation preferences.")) }
    }

    private func bubble(_ sender: String, text: String, isReader: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(sender).font(.caption.weight(.semibold)).foregroundColor(.secondary)
            Text(text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(isReader ? Color.accentColor.opacity(0.10) : Color(nsColor: .windowBackgroundColor))
        .cornerRadius(8)
    }
}
