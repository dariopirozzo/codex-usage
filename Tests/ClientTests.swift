import Foundation
import Darwin

@main struct ClientTests {
    static func main() async throws {
        let client = CodexAppServerClient()
        let first = try await client.fetchRateLimits()
        assert(first.fiveHour?.windowDurationMinutes == 300)
        assert(first.weekly?.windowDurationMinutes == 10080)
        print("Consulta 1: 5h \(first.fiveHour!.usedPercent)% usado, semanal \(first.weekly!.usedPercent)% usado")
        let second = try await client.fetchRateLimits()
        assert(second.fiveHour != nil)
        print("Consulta 2: conexión persistente OK")
        let lookup = Process()
        lookup.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        lookup.arguments = ["-P", "\(getpid())"]
        let pipe = Pipe(); lookup.standardOutput = pipe
        try lookup.run(); lookup.waitUntilExit()
        let ids = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        if let pid = ids.split(separator: "\n").compactMap({ Int32($0) }).first {
            kill(pid, SIGTERM)
            usleep(200_000)
            do { _ = try await client.fetchRateLimits() }
            catch { print("Proceso terminado: error controlado OK") }
            let recovered = try await client.fetchRateLimits()
            assert(recovered.fiveHour != nil)
            print("Siguiente consulta: recuperación OK")
        } else { fatalError("No se encontró app-server hijo") }
        await client.stop()
        let third = try await client.fetchRateLimits()
        assert(third.fiveHour != nil)
        print("Consulta 3: reinicio del proceso OK")
        await client.stop()

        let fixture = FileManager.default.currentDirectoryPath + "/Tests/FakeAppServer.py"
        let notifier = CodexAppServerClient(executablePath: fixture)
        let updates = await notifier.updates()
        let initial = try await notifier.fetchRateLimits()
        assert(initial.resetCredits?.availableCount == 1)
        assert(initial.resetCredits?.credits?.first?.canUse == true)
        assert(initial.fiveHour?.usedPercent == 20)
        assert(initial.weekly?.usedPercent == 40)
        let changed = await withTaskGroup(of: RateLimitSnapshot?.self) { group in
            group.addTask {
                for await update in updates { return update }
                return nil
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(3))
                return nil
            }
            let result = await group.next()!
            group.cancelAll()
            return result
        }
        assert(changed?.fiveHour?.usedPercent == 33)
        assert(changed?.weekly?.usedPercent == 40)
        print("Notificación en reposo: 5h actualizadas, semanal conservada OK")
        assert(changed?.resetCredits?.availableCount == 1)
        let key = UUID().uuidString
        let outcome = try await notifier.consumeResetCredit(id: "fake-credit", idempotencyKey: key)
        assert(outcome == .reset)
        let repeated = try await notifier.consumeResetCredit(id: "fake-credit", idempotencyKey: key)
        assert(repeated == .reset)
        let refreshed = try await notifier.fetchRateLimits()
        assert(refreshed.resetCredits?.availableCount == 0)
        assert(refreshed.resetCredits?.credits?.isEmpty == true)
        print("Consumo simulado y reintento idempotente OK; ningún crédito real consumido")
        await notifier.stop()
    }
}
