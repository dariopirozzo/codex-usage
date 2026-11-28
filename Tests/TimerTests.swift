import Foundation

@main struct TimerTests {
    @MainActor static func main() async throws {
        let model = UsageViewModel(refreshIntervalSeconds: 1)
        try await Task.sleep(for: .seconds(2))
        guard let first = model.snapshot?.fetchedAt else { fatalError("No se obtuvo primer dato") }
        try await Task.sleep(for: .seconds(2))
        guard let second = model.snapshot?.fetchedAt, second > first else { fatalError("Timer no actualizó") }
        model.stop()
        print("Timer: actualización repetida OK")
    }
}
