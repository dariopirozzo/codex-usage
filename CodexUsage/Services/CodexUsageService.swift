import Foundation

final class CodexUsageService {
    private let client = CodexAppServerClient()
    func fetch() async throws -> RateLimitSnapshot { try await client.fetchRateLimits() }
    func updates() async -> AsyncStream<RateLimitSnapshot> { await client.updates() }
    func consumeResetCredit(id: String, idempotencyKey: String) async throws -> ResetOutcome {
        try await client.consumeResetCredit(id: id, idempotencyKey: idempotencyKey)
    }
    func stop() async { await client.stop() }
}
