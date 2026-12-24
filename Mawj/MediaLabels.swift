import Foundation
import MawjCore

enum MediaLabels {
    static func bytes(_ value: Int64) -> String { ByteCountFormatter.string(fromByteCount: value, countStyle: .file) }
    static func duration(_ value: Double?) -> String? {
        guard let value, value.isFinite, value > 0, value < 1e9 else { return nil }
        let seconds = Int(value)
        if seconds >= 3600 { return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60) }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
    static func shortETA(_ value: Double) -> String? {
        guard value.isFinite, value > 0, value < 1e9 else { return nil }
        if value < 60 { return L10n.t("< 1 min") }
        if value < 3600 { return L10n.format("≈ %d min", Int(ceil(value / 60))) }
        return L10n.format("≈ %d hr", Int(ceil(value / 3600)))
    }
    static func codec(_ value: String) -> String {
        switch value {
        case "h264": L10n.t("H.264")
        case "hevc": L10n.t("HEVC (H.265)")
        case "av1": L10n.t("AV1")
        case "vp9": L10n.t("VP9")
        default: value.uppercased()
        }
    }
}
