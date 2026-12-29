import SwiftUI
import AppKit

final class HighlightingTextView: NSTextView {
    var interfaceLanguage: SummaryLanguage = .english
    var storedHighlights: Set<String> = []
    var onToggleHighlight: ((String) -> Void)?
    var onExplainJargon: ((String) -> Void)? = nil
    private var measuredWidth: CGFloat = 0

    private var normalizedSelection: String {
        let range = selectedRange()
        guard range.location != NSNotFound, range.length > 0, NSMaxRange(range) <= (string as NSString).length else { return "" }
        return TextHighlightSelection.normalized((string as NSString).substring(with: range))
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let selection = normalizedSelection
        guard !selection.isEmpty, onToggleHighlight != nil else { return super.menu(for: event) }
        let menu = NSMenu()
        let highlight = NSMenuItem(title: interfaceLanguage.ui(TextHighlightSelection.menuTitle(selection: selection, highlighted: storedHighlights)), action: #selector(toggleCurrentSelection), keyEquivalent: "")
        highlight.target = self
        menu.addItem(highlight)
        if onExplainJargon != nil && JargonGlossary.term(selection) != nil {
            let explain = NSMenuItem(title: interfaceLanguage.ui("Explain Jargon"), action: #selector(explainCurrentSelection), keyEquivalent: "")
            explain.target = self
            menu.addItem(explain)
        }
        menu.addItem(.separator())
        let copyItem = NSMenuItem(title: interfaceLanguage.ui("Copy"), action: #selector(copy(_:)), keyEquivalent: "c")
        copyItem.keyEquivalentModifierMask = [.command]
        copyItem.target = self
        menu.addItem(copyItem)
        return menu
    }

    @objc private func toggleCurrentSelection() {
        let selection = normalizedSelection
        if !selection.isEmpty { onToggleHighlight?(selection) }
    }

    @objc private func explainCurrentSelection() {
        if let term = JargonGlossary.term(normalizedSelection) { onExplainJargon?(term) }
    }

    override func layout() {
        super.layout()
        if abs(bounds.width - measuredWidth) > 0.5 {
            measuredWidth = bounds.width
            invalidateIntrinsicContentSize()
        }
    }

    override var intrinsicContentSize: NSSize {
        guard let textContainer, let layoutManager else { return super.intrinsicContentSize }
        textContainer.containerSize = NSSize(width: max(bounds.width, 1), height: .greatestFiniteMagnitude)
        layoutManager.ensureLayout(for: textContainer)
        let used = layoutManager.usedRect(for: textContainer)
        return NSSize(width: NSView.noIntrinsicMetric, height: ceil(used.height + textContainerInset.height * 2 + 1))
    }
}

struct SelectableHighlightText: NSViewRepresentable {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    let attributedText: NSAttributedString
    let highlights: Set<String>
    var onToggleHighlight: ((String) -> Void)?
    var onExplainJargon: ((String) -> Void)? = nil

    func makeNSView(context: Context) -> HighlightingTextView {
        let view = HighlightingTextView(frame: .zero)
        view.isEditable = false
        view.isSelectable = true
        view.drawsBackground = false
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.textContainer?.widthTracksTextView = true
        view.isHorizontallyResizable = false
        view.isVerticallyResizable = true
        view.minSize = .zero
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        view.setContentHuggingPriority(.required, for: .vertical)
        view.setContentCompressionResistancePriority(.required, for: .vertical)
        view.linkTextAttributes = [.foregroundColor: NSColor.linkColor, .underlineStyle: NSUnderlineStyle.single.rawValue]
        return view
    }

    func updateNSView(_ view: HighlightingTextView, context: Context) {
        view.interfaceLanguage = SummaryLanguage(rawValue: locale.identifier) ?? .english
        view.storedHighlights = highlights
        view.onToggleHighlight = onToggleHighlight
        view.onExplainJargon = onExplainJargon
        let rendered = NSMutableAttributedString(attributedString: attributedText)
        let source = rendered.string
        let fullRange = NSRange(location: 0, length: rendered.length)
        rendered.addAttribute(.foregroundColor, value: ReadingTextAppearance.foregroundColor(for: colorScheme), range: fullRange)
        rendered.enumerateAttribute(.link, in: fullRange) { value, range, _ in
            if value != nil { rendered.addAttribute(.foregroundColor, value: NSColor.linkColor, range: range) }
        }
        for range in SentenceHighlights.ranges(in: source, matching: highlights) {
            let nsRange = NSRange(range, in: source)
            rendered.addAttribute(.backgroundColor, value: NSColor.systemYellow.withAlphaComponent(0.42), range: nsRange)
        }
        if !view.attributedString().isEqual(to: rendered) { view.textStorage?.setAttributedString(rendered) }
        DispatchQueue.main.async { view.invalidateIntrinsicContentSize() }
    }
}

enum ReadingTextAppearance {
    static func foregroundColor(for colorScheme: ColorScheme) -> NSColor {
        colorScheme == .dark ? .white : .textColor
    }
}
