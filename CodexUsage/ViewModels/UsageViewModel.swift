import Foundation
import ServiceManagement
import OSLog

@MainActor
final class UsageViewModel: ObservableObject {
    @Published var snapshot: RateLimitSnapshot?
    @Published var consumingCreditID: String?
    @Published var resetMessage: String?
    private var resetAttemptKeys: [String: String] = [:]
    private var completedCreditIDs: Set<String> = []
    @Published var isRefreshing = false
    @Published var errorMessage: String?
    @Published var launchAtLogin = LaunchAtLoginManager.isEnabled
    private let service = CodexUsageService()
    private let logger = Logger(subsystem: "com.dariopirozzo.CodexUsage", category: "usage")
    private var timer: Task<Void, Never>?
    private var updatesTask: Task<Void, Never>?
    private let refreshIntervalSeconds: Double

    init(refreshIntervalSeconds: Double = 120) {
        self.refreshIntervalSeconds = refreshIntervalSeconds
        Task { @MainActor [weak self] in self?.start() }
    }

    var menuTitle: String {
        guard let window = snapshot?.menuWindow else { return "--" }
        let remaining = window.remainingPercent
        return (remaining < 10 ? "⚠ " : "") + "\(remaining)%"
    }

    func start() {
        guard timer == nil else { return }
        if !LaunchAtLoginManager.isEnabled {
            do { try LaunchAtLoginManager.enable() }
            catch { errorMessage = "No se pudo configurar el inicio automático" }
        }
        launchAtLogin = LaunchAtLoginManager.isEnabled
        logger.info("Login at startup: \(self.launchAtLogin)")
        Diagnostics.record("Login at startup: \(launchAtLogin)")
        updatesTask = Task { [weak self] in
            guard let self else { return }
            for await update in await service.updates() {
                snapshot = update
                errorMessage = nil
                logger.info("Usage updated by app-server notification")
                Diagnostics.record("Notification OK; 5h used \(update.fiveHour?.clampedUsedPercent ?? -1)%; weekly used \(update.weekly?.clampedUsedPercent ?? -1)%")
            }
        }
        refresh()
        let interval = refreshIntervalSeconds
        timer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                if Task.isCancelled { break }
                self?.refresh()
            }
        }
    }

    func refresh() {
        guard !isRefreshing, consumingCreditID == nil else { return }
        isRefreshing = true
        Task {
            do {
                let fetched = try await service.fetch()
                if snapshot == nil || fetched.fetchedAt >= snapshot!.fetchedAt {
                    snapshot = fetched
                }
                errorMessage = nil
                logger.info("Usage refreshed; five-hour used: \(self.snapshot?.fiveHour?.clampedUsedPercent ?? -1), weekly used: \(self.snapshot?.weekly?.clampedUsedPercent ?? -1)")
                Diagnostics.record("Refresh OK; 5h used \(snapshot?.fiveHour?.clampedUsedPercent ?? -1)%; weekly used \(snapshot?.weekly?.clampedUsedPercent ?? -1)%")
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "No se pudo actualizar"
                logger.error("Usage refresh failed: \(self.errorMessage ?? "unknown", privacy: .public)")
                Diagnostics.record("Refresh failed: \(errorMessage ?? "unknown")")
            }
            isRefreshing = false
        }
    }

    func canUse(_ credit: ResetCredit) -> Bool {
        credit.canUse && !completedCreditIDs.contains(credit.id) && consumingCreditID == nil && !isRefreshing
    }

    func useResetCredit(_ credit: ResetCredit) {
        guard canUse(credit) else { return }
        consumingCreditID = credit.id
        resetMessage = nil
        let key = resetAttemptKeys[credit.id] ?? UUID().uuidString
        resetAttemptKeys[credit.id] = key
        Task {
            do {
                let outcome = try await service.consumeResetCredit(id: credit.id, idempotencyKey: key)
                resetMessage = outcome.message
                resetAttemptKeys.removeValue(forKey: credit.id)
                if outcome != .nothingToReset { completedCreditIDs.insert(credit.id) }
            } catch {
                resetMessage = "No se pudo confirmar el uso. Actualizá antes de reintentar."
            }
            // Reconcile even after an uncertain response, without replaying the mutation.
            do {
                snapshot = try await service.fetch()
                errorMessage = nil
            } catch {
                errorMessage = "No se pudo actualizar el saldo de reinicios"
            }
            consumingCreditID = nil
        }
    }

    func toggleLaunchAtLogin() {
        do {
            if launchAtLogin { try LaunchAtLoginManager.disable() }
            else { try LaunchAtLoginManager.enable() }
            launchAtLogin = LaunchAtLoginManager.isEnabled
            errorMessage = nil
        } catch {
            errorMessage = "No se pudo configurar el inicio automático"
            launchAtLogin = LaunchAtLoginManager.isEnabled
        }
    }

    func stop() {
        timer?.cancel()
        timer = nil
        updatesTask?.cancel()
        updatesTask = nil
        Task { await service.stop() }
    }
}
