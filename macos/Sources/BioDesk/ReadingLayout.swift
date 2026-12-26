import Foundation

struct ReadingBlock {
    var kind: String
    var text: String
    var marker = ""
    var indent = 0
}

enum ReadingLayout {
    static func blocks(_ text: String) -> [ReadingBlock] {
        var result: [ReadingBlock] = []
        var current: ReadingBlock?
        func flush() { if let b = current, !b.text.isEmpty { result.append(b) }; current = nil }
        let bullet = try! NSRegularExpression(pattern: "^(\\s*)([-*+]|[0-9]+[.)])\\s+(.+)$")
        for line in text.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { flush(); continue }
            if ["---", "***", "___"].contains(trimmed) { flush(); result.append(ReadingBlock(kind: "rule", text: "")); continue }
            if trimmed.hasPrefix("#") {
                flush(); result.append(ReadingBlock(kind: "heading", text: trimmed.replacingOccurrences(of: "^#+\\s*", with: "", options: .regularExpression))); continue
            }
            if trimmed.hasPrefix("**"), trimmed.hasSuffix("**"), trimmed.count > 4, !trimmed.dropFirst(2).dropLast(2).contains("**") {
                flush(); result.append(ReadingBlock(kind: "heading", text: String(trimmed.dropFirst(2).dropLast(2)))); continue
            }
            let ns = line as NSString
            if let m = bullet.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) {
                flush(); let mark = ns.substring(with: m.range(at: 2))
                current = ReadingBlock(kind: "bullet", text: ns.substring(with: m.range(at: 3)), marker: ["-", "*", "+"].contains(mark) ? "•" : mark, indent: ns.substring(with: m.range(at: 1)).count / 2)
            } else if current != nil { current!.text += "\n" + trimmed }
            else { current = ReadingBlock(kind: "body", text: trimmed) }
        }
        flush(); return result
    }
}

enum SentenceHighlights {
    static func sentences(_ text: String) -> [String] {
        var result: [String] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: .bySentences) { substring, _, _, _ in
            let sentence = (substring ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !sentence.isEmpty { result.append(sentence) }
        }
        return result
    }

    static func ranges(in text: String, matching selected: Set<String>) -> [Range<String.Index>] {
        var matches: [Range<String.Index>] = []
        for sentence in selected where !sentence.isEmpty {
            var searchRange = text.startIndex..<text.endIndex
            while let range = text.range(of: sentence, range: searchRange) {
                matches.append(range)
                searchRange = range.upperBound..<text.endIndex
            }
        }
        return matches.sorted { $0.lowerBound < $1.lowerBound }
    }

    static func candidates(in markdown: String) -> [String] {
        var seen: Set<String> = []
        return ReadingLayout.blocks(markdown).flatMap { block -> [String] in
            guard block.kind != "rule" else { return [] }
            let attributed = (try? AttributedString(markdown: block.text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(block.text)
            return sentences(String(attributed.characters))
        }.filter { seen.insert($0).inserted }
    }
}

enum TextHighlightSelection {
    static func normalized(_ selection: String) -> String {
        selection.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func menuTitle(selection: String, highlighted: Set<String>) -> String {
        highlighted.contains(normalized(selection)) ? "Remove Highlight" : "Highlight Selection"
    }
}
