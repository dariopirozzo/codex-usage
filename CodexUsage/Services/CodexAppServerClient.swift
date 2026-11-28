import Foundation

actor CodexAppServerClient {
    private let runner: ProcessRunner
    private var initialized = false
    private var nextID = 1
    private var generation = 0
    private var listener: Task<Void, Never>?
    private var pending: [Int: CheckedContinuation<[String: Any], Error>] = [:]
    private var timeouts: [Int: Task<Void, Never>] = [:]
    private var lastSnapshot: RateLimitSnapshot?
    private var updateContinuation: AsyncStream<RateLimitSnapshot>.Continuation?

    init(executablePath: String? = nil) {
        runner = ProcessRunner(executablePath: executablePath)
    }

    func updates() -> AsyncStream<RateLimitSnapshot> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            updateContinuation?.finish()
            updateContinuation = continuation
        }
    }

    func fetchRateLimits() async throws -> RateLimitSnapshot {
        do {
            if !initialized {
                if runner.process == nil { try startConnection() }
                let initializedResponse = try await request("initialize", params: ["clientInfo": ["name": "Codex Usage", "version": "1.0.0"]])
                guard initializedResponse["result"] != nil else { throw UsageError.serverUnavailable }
                try runner.send(["method": "initialized", "params": [:]])
                initialized = true
            }
            let response = try await request("account/rateLimits/read", params: ["excludeResetCreditDetails": false])
            if let error = response["error"] as? [String: Any] {
                let message = (error["message"] as? String ?? "").lowercased()
                if message.contains("login") || message.contains("logged in") || message.contains("auth") || message.contains("forbidden") { throw UsageError.notAuthenticated }
                throw UsageError.serverUnavailable
            }
            guard let result = response["result"] as? [String: Any] else { throw UsageError.invalidResponse }
            guard let snapshot = RateLimitSnapshot(result: result) else { throw UsageError.usageUnavailable }
            lastSnapshot = snapshot
            return snapshot
        } catch {
            disconnect()
            throw error
        }
    }

    func consumeResetCredit(id: String, idempotencyKey: String) async throws -> ResetOutcome {
        if !initialized { _ = try await fetchRateLimits() }
        // Never automatically retry a mutation; the caller retains the attempt key.
        let response = try await request("account/rateLimitResetCredit/consume", params: [
            "creditId": id, "idempotencyKey": idempotencyKey
        ])
        guard response["error"] == nil,
              let result = response["result"] as? [String: Any],
              let value = result["outcome"] as? String,
              let outcome = ResetOutcome(rawValue: value) else { throw UsageError.invalidResponse }
        return outcome
    }

    private func startConnection() throws {
        let messages = try runner.start()
        generation += 1
        let currentGeneration = generation
        listener = Task { [weak self] in
            for await message in messages {
                await self?.receive(message, generation: currentGeneration)
            }
            await self?.connectionClosed(generation: currentGeneration)
        }
    }

    private func request(_ method: String, params: [String: Any]) async throws -> [String: Any] {
        let id = nextID; nextID += 1
        return try await withCheckedThrowingContinuation { continuation in
            pending[id] = continuation
            do {
                try runner.send(["id": id, "method": method, "params": params])
                timeouts[id] = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(15))
                    await self?.timeout(id: id)
                }
            } catch {
                finishRequest(id: id, result: .failure(error))
            }
        }
    }

    private func receive(_ message: [String: Any], generation: Int) {
        guard generation == self.generation else { return }
        if let id = message["id"] as? Int {
            finishRequest(id: id, result: .success(message))
        } else if message["method"] as? String == "account/rateLimits/updated",
                  let params = message["params"] as? [String: Any],
                  let snapshot = RateLimitSnapshot(result: params, preserving: lastSnapshot) {
            lastSnapshot = snapshot
            updateContinuation?.yield(snapshot)
        }
    }

    private func finishRequest(id: Int, result: Result<[String: Any], Error>) {
        timeouts.removeValue(forKey: id)?.cancel()
        pending.removeValue(forKey: id)?.resume(with: result)
    }

    private func timeout(id: Int) {
        finishRequest(id: id, result: .failure(UsageError.serverUnavailable))
    }

    private func connectionClosed(generation: Int) {
        guard generation == self.generation else { return }
        disconnect()
    }

    private func disconnect() {
        generation += 1
        listener?.cancel()
        listener = nil
        initialized = false
        lastSnapshot = nil
        runner.stop()
        timeouts.values.forEach { $0.cancel() }
        timeouts.removeAll()
        let awaiting = Array(pending.values)
        pending.removeAll()
        awaiting.forEach { $0.resume(throwing: UsageError.serverUnavailable) }
    }

    func stop() {
        disconnect()
        updateContinuation?.finish()
        updateContinuation = nil
    }
}
