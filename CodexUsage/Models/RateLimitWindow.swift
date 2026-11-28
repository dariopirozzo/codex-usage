import Foundation

struct RateLimitWindow: Equatable {
    let usedPercent: Int
    let windowDurationMinutes: Int?
    let resetsAt: Date?

    var remainingPercent: Int { max(0, 100 - min(100, max(0, usedPercent))) }
    var clampedUsedPercent: Int { min(100, max(0, usedPercent)) }

    init?(dictionary: [String: Any]) {
        guard let used = dictionary["usedPercent"] as? Int else { return nil }
        usedPercent = used
        windowDurationMinutes = dictionary["windowDurationMins"] as? Int
        if let timestamp = dictionary["resetsAt"] as? NSNumber {
            resetsAt = Date(timeIntervalSince1970: timestamp.doubleValue)
        } else {
            resetsAt = nil
        }
    }
}
