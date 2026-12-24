import Foundation
#if canImport(SwiftUI)
    import SwiftUI
#endif

/// In-app language choice. System Default follows the device language.
public enum AppLanguage: String, CaseIterable, Sendable {
    case system
    case arabic
    case english

    public static let storageKey = "appLanguage"

    public var locale: Locale {
        switch self {
        case .system:
            return Locale.autoupdatingCurrent
        case .arabic:
            return Locale(identifier: "ar")
        case .english:
            return Locale(identifier: "en")
        }
    }

    public var isRightToLeft: Bool { resolvedLanguageCode == "ar" }

    public var resolvedLanguageCode: String {
        switch self {
        case .arabic: return "ar"
        case .english: return "en"
        case .system:
            let preferred = Locale.preferredLanguages.first ?? Locale.autoupdatingCurrent.identifier
            return preferred.lowercased().hasPrefix("ar") ? "ar" : "en"
        }
    }

    public static var current: AppLanguage {
        let raw = UserDefaults.standard.string(forKey: storageKey) ?? AppLanguage.system.rawValue
        return AppLanguage(rawValue: raw) ?? .system
    }
}

/// Looks up English source strings in the Arabic or English tables for the selected language.
public enum L10n {
    public static func t(_ key: String) -> String {
        localized(key, language: AppLanguage.current)
    }

    public static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), locale: AppLanguage.current.locale, arguments: arguments)
    }

    public static func localized(_ key: String, language: AppLanguage) -> String {
        let code = language.resolvedLanguageCode
        for bundle in bundles {
            if let path = bundle.path(forResource: code, ofType: "lproj"),
                let localized = Bundle(path: path)
            {
                let value = localized.localizedString(forKey: key, value: nil, table: nil)
                if value != key { return value }
            }
            let value = bundle.localizedString(forKey: key, value: nil, table: nil)
            if value != key { return value }
        }
        return key
    }

    private static var bundles: [Bundle] {
        var result: [Bundle] = []
        #if SWIFT_PACKAGE
            result.append(Bundle.module)
        #endif
        result.append(Bundle.main)
        return result
    }
}

#if canImport(SwiftUI)
    extension View {
        /// Applies the in-app language, locale, and layout direction without requiring a restart.
        public func mawjLocalization() -> some View {
            modifier(MawjLocalizationModifier())
        }
    }

    private struct MawjLocalizationModifier: ViewModifier {
        @AppStorage(AppLanguage.storageKey) private var languageRaw = AppLanguage.system.rawValue

        func body(content: Content) -> some View {
            let language = AppLanguage(rawValue: languageRaw) ?? .system
            content
                .environment(\.locale, language.locale)
                .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
                .id(languageRaw + language.resolvedLanguageCode)
        }
    }
#endif
