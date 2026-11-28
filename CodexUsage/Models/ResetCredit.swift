import Foundation

struct ResetCredit: Identifiable {
    let id: String
    let title: String
    let expiresAt: Date?
    let status: String
    let resetType: String

    init?(dictionary: [String: Any]) {
        guard let id = dictionary["id"] as? String else { return nil }
        self.id = id
        title = dictionary["title"] as? String ?? "Reinicio de límites"
        status = dictionary["status"] as? String ?? "unknown"
        resetType = dictionary["resetType"] as? String ?? "unknown"
        expiresAt = (dictionary["expiresAt"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
    }

    var canUse: Bool {
        status == "available" && resetType == "codexRateLimits" && (expiresAt.map { $0 > Date() } ?? true)
    }
}

struct ResetCredits {
    let availableCount: Int
    let credits: [ResetCredit]?

    init?(dictionary: [String: Any]) {
        guard let count = dictionary["availableCount"] as? Int, count >= 0 else { return nil }
        availableCount = count
        credits = (dictionary["credits"] as? [[String: Any]])?.compactMap(ResetCredit.init)
    }
}

enum ResetOutcome: String {
    case reset, nothingToReset, noCredit, alreadyRedeemed

    var message: String {
        switch self {
        case .reset: return "Reinicio aplicado."
        case .nothingToReset: return "No hay límites para reiniciar."
        case .noCredit: return "El reinicio ya no está disponible."
        case .alreadyRedeemed: return "Este reinicio ya fue utilizado."
        }
    }
}
