import Foundation

extension SummaryLanguage {
    private static let interfaceBundles: [SummaryLanguage: Bundle] = Dictionary(
        uniqueKeysWithValues: allCases.compactMap { language in
            let url = Resources.directory.appendingPathComponent(language.rawValue + ".lproj")
            return Bundle(url: url).map { (language, $0) }
        }
    )

    func ui(_ key: String) -> String {
        Self.interfaceBundles[self]?.localizedString(forKey: key, value: key, table: nil) ?? key
    }

    func ui(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: ui(key), locale: locale, arguments: arguments)
    }
    func weekday(_ day: Int) -> String {
        guard (1...7).contains(day) else { return "?" }
        let formatter = DateFormatter()
        formatter.locale = locale
        return formatter.shortWeekdaySymbols[day - 1]
    }
}
