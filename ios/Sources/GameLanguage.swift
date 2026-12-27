import Foundation

/// Language that games are told the phone has.
enum GameLanguage {
    /// Codes with the region real phones reported: many games compare the whole code, and "ru-KZ" means nothing to them.
    static let codes = ["ru-RU", "en-US", "uk-UA", "kk-KZ", "be-BY", "de-DE", "fr-FR", "es-ES", "it-IT", "pt-BR", "pt-PT", "pl-PL", "cs-CZ", "sk-SK", "tr-TR",
                        "nl-NL", "sv-SE", "da-DK", "fi-FI", "no-NO", "hu-HU", "ro-RO", "bg-BG", "hr-HR", "el-GR", "id-ID", "vi-VN", "th-TH",
                        "zh-CN", "zh-TW", "ja-JP", "ko-KR", "ar-AE", "he-IL"]

    static func name(_ code: String) -> String {
        let l = Locale(identifier: T("ru", "en"))
        let language = String(code.prefix(2))
        let name = l.localizedString(forLanguageCode: language) ?? code
        let same = codes.filter { $0.hasPrefix(language) }.count > 1
        let region = same ? l.localizedString(forRegionCode: String(code.suffix(2))).map { " (\($0))" } ?? "" : ""
        return name.prefix(1).uppercased() + name.dropFirst() + region
    }

    /// The phone's own language
    static var system: String {
        let l = Locale(identifier: Locale.preferredLanguages.first ?? "en-US")
        var language = l.languageCode ?? "en"
        if language == "nb" || language == "nn" { language = "no" }
        if language == "zh" { return l.scriptCode == "Hant" || ["TW", "HK", "MO"].contains(l.regionCode ?? "") ? "zh-TW" : "zh-CN" }
        if language == "pt" { return l.regionCode == "PT" ? "pt-PT" : "pt-BR" }
        return codes.first { $0.hasPrefix(language + "-") } ?? "\(language)-\(l.regionCode ?? "US")"
    }

    /// The game's own choice, then the common one, then the phone
    static func resolve(_ own: String) -> String {
        if !own.isEmpty { return own }
        let common = AppSettings.shared.gameLanguage
        return common.isEmpty ? system : common
    }
}
