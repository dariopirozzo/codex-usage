import Foundation

struct RateLimitSnapshot {
    let fiveHour: RateLimitWindow?
    let weekly: RateLimitWindow?
    let primary: RateLimitWindow?
    let secondary: RateLimitWindow?
    let resetCredits: ResetCredits?
    let fetchedAt: Date

    var menuWindow: RateLimitWindow? { fiveHour ?? primary }

    init?(result: [String: Any], fetchedAt: Date = Date(), preserving previous: RateLimitSnapshot? = nil) {
        let buckets = result["rateLimitsByLimitId"] as? [String: [String: Any]]
        let singleBucket = result["rateLimits"] as? [String: Any]
        let isCodex = (singleBucket?["limitId"] as? String).map { $0 == "codex" } ?? true
        let bucket = buckets?["codex"] ?? (isCodex ? singleBucket : nil)
        guard let bucket else { return nil }
        primary = bucket.keys.contains("primary")
            ? (bucket["primary"] as? [String: Any]).flatMap(RateLimitWindow.init)
            : previous?.primary
        secondary = bucket.keys.contains("secondary")
            ? (bucket["secondary"] as? [String: Any]).flatMap(RateLimitWindow.init)
            : previous?.secondary
        let windows = [primary, secondary].compactMap { $0 }
        fiveHour = windows.first { $0.windowDurationMinutes == 300 }
        weekly = windows.first { $0.windowDurationMinutes == 10080 }
        resetCredits = result.keys.contains("rateLimitResetCredits")
            ? (result["rateLimitResetCredits"] as? [String: Any]).flatMap(ResetCredits.init)
            : previous?.resetCredits
        self.fetchedAt = fetchedAt
        guard !windows.isEmpty else { return nil }
    }
}
