import Foundation

enum AppCopy {
    static func text(_ key: String.LocalizationValue) -> String {
        String(
            localized: key,
            locale: AppLanguageStore.shared.resolvedLocale
        )
    }
}
