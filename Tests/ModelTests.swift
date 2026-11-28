import Foundation

@main struct ModelTests {
    static func main() {
        func window(_ used: Int, _ duration: Int? = nil, _ reset: Int? = nil) -> RateLimitWindow {
            var data: [String: Any] = ["usedPercent": used]
            if let duration { data["windowDurationMins"] = duration }
            if let reset { data["resetsAt"] = reset }
            return RateLimitWindow(dictionary: data)!
        }
        assert(window(27).remainingPercent == 73)
        assert(window(100).remainingPercent == 0)
        assert(window(130).remainingPercent == 0)
        assert(window(-5).remainingPercent == 100)
        assert(window(20, 300, 1_797_536_000).resetsAt!.timeIntervalSince1970 == 1_797_536_000)
        assert(RateLimitWindow(dictionary: [:]) == nil)
        let result: [String: Any] = ["rateLimitsByLimitId": ["codex": [
            "primary": ["usedPercent": 27, "windowDurationMins": 10080],
            "secondary": ["usedPercent": 38, "windowDurationMins": 300]
        ]]]
        let snapshot = RateLimitSnapshot(result: result)!
        assert(snapshot.fiveHour?.usedPercent == 38)
        assert(snapshot.weekly?.usedPercent == 27)
        assert(RateLimitSnapshot(result: ["rateLimits": [:]]) == nil)
        assert(ResetCredits(dictionary: ["availableCount": 3, "credits": NSNull()])?.credits == nil)
        assert(ResetCredits(dictionary: ["availableCount": 3, "credits": []])?.availableCount == 3)
        assert(ResetCredit(dictionary: ["id": "expired", "status": "available", "resetType": "codexRateLimits", "expiresAt": 1])?.canUse == false)
        assert(ResetCredit(dictionary: ["id": "unknown", "status": "unknown"])?.canUse == false)
        assert(ResetCredit(dictionary: ["id": "active", "status": "available", "resetType": "codexRateLimits", "expiresAt": NSNull()])?.canUse == true)
        print("ModelTests: límites y reinicios OK")
    }
}
