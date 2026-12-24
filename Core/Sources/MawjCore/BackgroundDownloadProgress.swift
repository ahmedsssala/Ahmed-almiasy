import Foundation

/// Progress for the entire download, including local processing and publishing.
/// Unknown transfer sizes stay indeterminate rather than inventing a percentage.
public struct BackgroundDownloadProgress: Equatable, Sendable {
    /// Shown instead of the media title while App Lock is on.
    public static let privateTitle = L10n.t("Mawj download")
    public let title: String
    public let subtitle: String
    public let total: Int64
    public let completed: Int64
    /// The current step's own progress, from 0 to 1, or nil while it is unknown.
    public let fraction: Double?
    /// "120 MB of 280 MB", or "120 MB" while the size is unknown. Only set while downloading.
    public let transferred: String?
    /// "3.4 MB/s".
    public let rate: String?
    /// "1m 20s left".
    public let remaining: String?
    /// App Lock is on, so nothing outside Mawj may name or picture the media, or control the download.
    public let hidesDetails: Bool

    public init(
        title: String, state: JobState, fraction: Double, known: Bool,
        phase: ProcessingPhase, paused: Bool, receivedBytes: Int64, expectedBytes: Int64 = 0,
        speed: Double = 0, eta: Double? = nil, hideDetails: Bool = false
    ) {
        self.title = hideDetails ? Self.privateTitle : title
        hidesDetails = hideDetails
        let value = fraction.isFinite ? min(1, max(0, fraction)) : 0
        self.fraction = state == .completed ? 1 : known && state.isActive ? value : nil
        let moving = state == .downloading && !paused
        rate = moving && speed.isFinite && speed > 0 ? Self.bytes(Int64(min(speed, 1e15))) + "/s" : nil
        remaining = moving && known ? eta.flatMap(Self.timeLeft) : nil
        transferred =
            state != .downloading || receivedBytes <= 0
            ? nil
            : Self.bytes(receivedBytes) + (expectedBytes > 0 ? L10n.t(" of ") + Self.bytes(expectedBytes) : "")
        switch state {
        case .queued, .resolving:
            subtitle = L10n.t("Finding media")
            total = -1
            completed = 0
        case .downloading:
            var parts: [String]
            if paused {
                parts = [L10n.t("Paused")]
            } else if known {
                parts = [L10n.t("Downloading"), L10n.format("%d%%", Int(value * 100))]
            } else {
                parts = [
                    L10n.t("Downloading"), Self.bytes(max(0, receivedBytes)),
                ]
            }
            if let rate { parts.append(rate) }
            if let remaining { parts.append(remaining) }
            subtitle = parts.joined(separator: " · ")
            total = known ? 1_000 : -1
            completed = known ? Int64(value * 900) : max(0, receivedBytes)
        case .processing:
            subtitle = paused ? L10n.t("Paused") : phase.label
            total = 1_000
            // Processing can retry without artwork/subtitles and its substeps
            // need not arrive in enum order. The session prevents regressions.
            completed = phase == .saving ? 990 : 900 + Int64(known ? value * 80 : 0)
        case .completed:
            subtitle = L10n.t("Saved to Library")
            total = 1_000
            completed = 1_000
        case .failed, .cancelled:
            subtitle = state == .cancelled ? L10n.t("Cancelled") : L10n.t("Download stopped")
            total = 1_000
            completed = 0
        }
    }

    private static func bytes(_ count: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: count, countStyle: .file)
    }

    private static func timeLeft(_ eta: Double) -> String? {
        guard eta.isFinite, eta > 0 else { return nil }
        let seconds = Int(min(eta.rounded(.up), 31_536_000))
        if seconds >= 3600 { return L10n.format("%dh %dm left", seconds / 3600, seconds % 3600 / 60) }
        if seconds >= 60 { return L10n.format("%dm %ds left", seconds / 60, seconds % 60) }
        return L10n.format("%ds left", seconds)
    }

    /// iOS expires continued processing tasks whose progress looks stalled, but
    /// merging, embedding artwork and saving report no progress. Each stalled
    /// heartbeat moves the count forward a little without ever finishing it.
    public static func heartbeat(completed: Int64, total: Int64) -> Int64 {
        guard total > 0 else { return completed + 1 }
        guard completed < total - 1 else { return completed }
        let step = max(1, (total - completed) / 50)
        return min(total - 1, completed + step)
    }
}

extension String {
    /// The longest start of this text that fits in `limit` UTF-8 bytes, without splitting a character.
    public func limited(toBytes limit: Int) -> String {
        guard utf8.count > limit else { return self }
        var result = ""
        var size = 0
        for character in self {
            size += character.utf8.count
            guard size <= limit else { break }
            result.append(character)
        }
        return result
    }
}
