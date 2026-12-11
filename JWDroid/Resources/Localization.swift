import Foundation

/// App language: follows the system or is forced from Settings (like LanguageManager on Android).
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, ru, kk, en

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return L.lang == "ru" ? "Как в системе" : (L.lang == "kk" ? "Жүйедегідей" : "System")
        case .ru: return "Русский"
        case .kk: return "Қазақша"
        case .en: return "English"
        }
    }

    /// Two-letter code used to look strings up.
    var code: String {
        switch self {
        case .system: return AppLanguage.systemCode
        case .ru: return "ru"
        case .kk: return "kk"
        case .en: return "en"
        }
    }

    static var systemCode: String {
        let preferred = Locale.preferredLanguages.first ?? "en"
        if preferred.hasPrefix("ru") { return "ru" }
        if preferred.hasPrefix("kk") { return "kk" }
        return "en"
    }
}

/// Localization lookup. The table itself is generated from the Android strings.xml files.
enum L {
    static var lang: String = "en"

    static func apply(_ language: String) {
        let appLang = AppLanguage(rawValue: language) ?? .system
        lang = appLang.code
    }

    static func t(_ key: String) -> String {
        if let row = ExtraStrings.all[key] {
            if let value = row[lang], !value.isEmpty { return value }
            if let value = row["en"], !value.isEmpty { return value }
        }
        if let row = StringsTable.all[key] {
            if let value = row[lang], !value.isEmpty { return value }
            if let value = row["en"], !value.isEmpty { return value }
        }
        return key
    }

    static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: t(key), arguments: args)
    }
}
