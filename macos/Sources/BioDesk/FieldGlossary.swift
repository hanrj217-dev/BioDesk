import Foundation

enum FieldGlossary {
    private struct Definition: Decodable {
        let terms: [String: JargonEntry]
        let aliases: [String]

        var keys: Set<String> {
            Set((aliases + terms.values.map(\.term)).map(JargonGlossary.lookupKey))
        }
    }

    private static let catalog: [String: [Definition]] = {
        let url = Resources.directory.appendingPathComponent("field-glossary.json")
        guard let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: [Definition]].self, from: data)) ?? [:]
    }()

    private static func definitions(in label: String) -> [Definition] {
        let normalized = ResearchInterests.normalized(label)
        if let field = ResearchField.allCases.first(where: { ResearchInterests.normalized($0.rawValue) == normalized }) {
            return catalog[field.rawValue, default: []]
        }
        return ResearchField.allCases.filter { field in
            field.searchTerms.contains { ResearchInterests.contains($0, in: normalized) }
        }.flatMap { catalog[$0.rawValue, default: []] }
    }

    static func entries(in label: String, language: SummaryLanguage, excluding entries: [JargonEntry] = []) -> [JargonEntry] {
        var seen = Set(entries.map { JargonGlossary.lookupKey($0.term) })
        return definitions(in: label).compactMap { definition in
            guard let entry = definition.terms[language.rawValue], seen.isDisjoint(with: definition.keys) else { return nil }
            seen.formUnion(definition.keys)
            return entry
        }
    }

    static func definition(for selection: String, in label: String, language: SummaryLanguage) -> JargonEntry? {
        let key = JargonGlossary.lookupKey(selection)
        guard !key.isEmpty else { return nil }
        return definitions(in: label).first(where: { $0.keys.contains(key) })?.terms[language.rawValue]
    }
}
