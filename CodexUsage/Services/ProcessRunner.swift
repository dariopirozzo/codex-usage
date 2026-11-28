import Foundation
import Darwin

enum UsageError: LocalizedError {
    case codexMissing, notAuthenticated, serverUnavailable, invalidResponse, usageUnavailable

    var errorDescription: String? {
        switch self {
        case .codexMissing: return "Codex CLI no encontrado"
        case .notAuthenticated: return "Iniciá sesión en Codex"
        case .serverUnavailable: return "App-server de Codex no disponible"
        case .invalidResponse: return "Respuesta inválida de Codex"
        case .usageUnavailable: return "Uso no disponible"
        }
    }
}

final class ProcessRunner {
    private(set) var process: Process?
    private let executablePath: String?
    private var input: Pipe?
    private var output: Pipe?
    private var buffer = Data()
    private let readQueue = DispatchQueue(label: "com.dariopirozzo.CodexUsage.appServerReader")
    private var readSource: DispatchSourceRead?
    private var messageContinuation: AsyncStream<[String: Any]>.Continuation?
    private var readerGeneration = 0

    init(executablePath: String? = nil) {
        self.executablePath = executablePath
    }

    static func locateCodex() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var candidates = ["/opt/homebrew/bin/codex", "/usr/local/bin/codex", "\(home)/.local/bin/codex"]
        let extensionRoot = URL(fileURLWithPath: home).appendingPathComponent(".vscode/extensions")
        if let entries = try? FileManager.default.contentsOfDirectory(atPath: extensionRoot.path) {
            for entry in entries.filter({ $0.hasPrefix("openai.chatgpt-") }).sorted(by: { $0.compare($1, options: .numeric) == .orderedDescending }) {
                candidates.append(extensionRoot.appendingPathComponent(entry).appendingPathComponent("bin/macos-aarch64/codex").path)
            }
        }
        candidates.append("/Applications/ChatGPT.app/Contents/Resources/codex")
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        candidates += path.split(separator: ":").map { "\($0)/codex" }
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    func start() throws -> AsyncStream<[String: Any]> {
        Darwin.signal(SIGPIPE, SIG_IGN)
        guard let executable = executablePath ?? Self.locateCodex() else { throw UsageError.codexMissing }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = ["app-server", "--stdio"]
        let input = Pipe(), output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { throw UsageError.serverUnavailable }
        self.process = process
        self.input = input
        self.output = output
        var continuation: AsyncStream<[String: Any]>.Continuation!
        let messages = AsyncStream<[String: Any]>(bufferingPolicy: .unbounded) {
            continuation = $0
        }
        readQueue.sync {
            buffer.removeAll()
            readerGeneration += 1
            let generation = readerGeneration
            messageContinuation = continuation
            let source = DispatchSource.makeReadSource(fileDescriptor: output.fileHandleForReading.fileDescriptor,
                                                       queue: readQueue)
            source.setEventHandler { [weak self] in self?.readMessages(generation: generation) }
            readSource = source
            source.resume()
        }
        return messages
    }

    func stop() {
        readQueue.sync {
            readerGeneration += 1
            readSource?.cancel()
            readSource = nil
            messageContinuation?.finish()
            messageContinuation = nil
            buffer.removeAll()
        }
        input?.fileHandleForWriting.closeFile()
        if let process, process.isRunning {
            process.terminate()
            process.waitUntilExit()
        }
        output?.fileHandleForReading.closeFile()
        process = nil; input = nil; output = nil
    }

    func send(_ object: [String: Any]) throws {
        guard process?.isRunning == true, let input,
              JSONSerialization.isValidJSONObject(object),
              var data = try? JSONSerialization.data(withJSONObject: object) else { throw UsageError.serverUnavailable }
        data.append(0x0A)
        do { try input.fileHandleForWriting.write(contentsOf: data) }
        catch { throw UsageError.serverUnavailable }
    }

    private func readMessages(generation: Int) {
        guard generation == readerGeneration, let output else { return }
        let fd = output.fileHandleForReading.fileDescriptor
        var bytes = [UInt8](repeating: 0, count: 4096)
        let count = Darwin.read(fd, &bytes, bytes.count)
        if count < 0 && errno == EINTR { return }
        guard count > 0 else {
            readSource?.cancel()
            readSource = nil
            messageContinuation?.finish()
            messageContinuation = nil
            return
        }
        buffer.append(contentsOf: bytes.prefix(count))
        guard buffer.count <= 1_000_000 else {
            readSource?.cancel()
            readSource = nil
            messageContinuation?.finish()
            messageContinuation = nil
            return
        }
        while let newline = buffer.firstIndex(of: 0x0A) {
            let line = buffer.prefix(upTo: newline)
            buffer.removeSubrange(...newline)
            guard let object = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any] else { continue }
            messageContinuation?.yield(object)
        }
    }
}
