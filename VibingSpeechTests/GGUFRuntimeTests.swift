import CryptoKit
import Darwin
import Foundation
import XCTest
@testable import VibingSpeech

final class GGUFRuntimeTests: XCTestCase {
    func testVerifiedHuggingFaceSnapshotLoadsWithoutNetwork() async throws {
        let fixture = try CacheFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        let cache = GGUFCache(root: fixture.directory)
        let downloaded = try await cache.download(model: fixture.model)
        XCTAssertEqual(downloaded, fixture.snapshot)
        XCTAssertEqual(try Data(contentsOf: downloaded), fixture.content)
        XCTAssertEqual(downloaded.resolvingSymlinksInPath(), fixture.blob)
    }

    func testInvalidRepositoryAndFilenameAreRejectedBeforeNetwork() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let cache = GGUFCache(root: root)
        for model in [
            GGUFModel(repository: "../escape", filename: "model.gguf"),
            GGUFModel(repository: "owner/repo", filename: "../model.gguf"),
            GGUFModel(repository: "owner/repo", filename: "/absolute.gguf"),
            GGUFModel(repository: "owner/repo?token=value", filename: "model.gguf")
        ] {
            do {
                _ = try await cache.download(model: model)
                XCTFail("Unsafe model location was accepted")
            } catch GGUFRuntimeError.invalidModel {
                // Invalid locations must fail without creating cache paths or contacting the Hub.
            }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.path))
    }

    func testCohereAudioAndStyleTokens() throws {
        let samples: [Float] = [-1.1, 0, 0.5, 1.1]
        let languages: [(LanguageMode, String)] = [
            (.auto, "unklang"), (.japanese, "ja"), (.english, "en"), (.chinese, "zh")
        ]
        for (language, token) in languages {
            for style in CohereTranscriptStyle.allCases {
                let body = try CohereTranscriber.requestBody(samples[...], language: language, style: style)
                let request = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
                let messages = try XCTUnwrap(request["messages"] as? [[String: Any]])
                XCTAssertEqual(messages.compactMap { $0["role"] as? String }, ["system", "user"])
                let expected = style == .clean ? "<|clean|>" : "<|verbatim|>"
                XCTAssertEqual(messages.first?["content"] as? String, "\(expected)<|\(token)|>")
                let parts = try XCTUnwrap(messages.last?["content"] as? [[String: Any]])
                XCTAssertEqual(parts.first?["type"] as? String, "input_audio")
                let audio = try XCTUnwrap(parts.first?["input_audio"] as? [String: String])
                XCTAssertEqual(audio["format"], "wav")
                let wav = try XCTUnwrap(Data(base64Encoded: audio["data"] ?? ""))
                XCTAssertEqual(wav.prefix(4), Data("RIFF".utf8))
                XCTAssertEqual(Array(wav[20..<28]), [1, 0, 1, 0, 128, 62, 0, 0])
                XCTAssertEqual(Array(wav.suffix(12)), [8, 0, 0, 0, 0, 128, 0, 0, 0, 64, 255, 127])
            }
        }
        XCTAssertThrowsError(try CohereTranscriber.requestBody([.nan], language: .auto, style: .clean))
    }

    func testCohereLongRecordingSplitsAtQuietWindowWithoutLosingSamples() {
        var samples = Array(repeating: Float(0.5), count: 71 * 16_000)
        samples.replaceSubrange(512_000..<513_600, with: repeatElement(0, count: 1600))
        var audio = samples[...]
        var chunks = [ArraySlice<Float>]()
        while !audio.isEmpty {
            let chunk = CohereTranscriber.nextChunk(audio)
            XCTAssertFalse(chunk.isEmpty)
            XCTAssertLessThanOrEqual(chunk.count, 35 * 16_000)
            chunks.append(chunk)
            audio = audio[chunk.endIndex...]
        }
        XCTAssertEqual(chunks.first?.endIndex, 512_800)
        XCTAssertEqual(chunks.count, 3)
        XCTAssertTrue(chunks.joined().elementsEqual(samples))
    }

    func testCohereRejectsOlderLlamaBeforeFetchingWeights() async throws {
        let fixture = try ServerFixture(version: "1.1.1")
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        let server = LocalLlamaServer(executableURL: fixture.executable)
        do {
            try await server.checkCohereSupport()
            XCTFail("Accepted a release without cohere_asr_v2 support")
        } catch GGUFRuntimeError.cohereUnsupported {}
    }

    func testCohereUsesPairedSnapshotAndStopsOnCancellation() async throws {
        let fixture = try ServerFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        let variant = ASRModelVariant.cohereTranscribe2Nano
        let snapshot = try CacheFixture(root: fixture.directory, model: GGUFModel(
            repository: variant.huggingFaceModelID, filename: variant.filename))
        let projector = snapshot.snapshot.deletingLastPathComponent()
            .appendingPathComponent(try XCTUnwrap(variant.projectorFilename))
        try FileManager.default.createSymbolicLink(at: projector, withDestinationURL: snapshot.blob)
        let server = LocalLlamaServer(executableURL: fixture.executable)
        let service = ASRService(cache: GGUFCache(root: fixture.directory), cohereServer: server)
        do {
            try await service.load(variant: variant)
            let samples = Array(repeating: Float(0.2), count: 36 * 16_000)
            let result = try await service.transcribe(
                samples: samples, languageMode: .japanese, cohereStyle: .clean, context: "private hint")
            XCTAssertEqual(result.text, "テスト1テスト2")
            let pending = Task { try await service.transcribe(samples: samples, languageMode: .english) }
            let marker = fixture.directory.appendingPathComponent("processing")
            let deadline = ContinuousClock.now + .seconds(5)
            while !FileManager.default.fileExists(atPath: marker.path), ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(25))
            }
            XCTAssertTrue(FileManager.default.fileExists(atPath: marker.path))
            await service.cancelInference()
            if case .success = await pending.result { XCTFail("Canceled transcription returned a late result") }
            let loaded = await service.loadedVariant
            XCTAssertNil(loaded)
            try await service.load(variant: variant)
            let auto = try await service.transcribe(samples: samples, languageMode: .auto)
            XCTAssertEqual(auto.text, "Hello1 Hello2")
            XCTAssertNil(auto.detectedLanguage)
            await service.unload()
        } catch {
            await service.unload()
            throw error
        }
    }

    func testPortFallbackAuthenticationAndOwnedProcessShutdown() async throws {
        let fixture = try ServerFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        let listener = try LoopbackListener()
        defer { listener.close() }
        let fallback = try LoopbackListener()
        let fallbackPort = fallback.port
        fallback.close()
        let owned = LocalLlamaServer(executableURL: fixture.executable, ports: [listener.port, fallbackPort])
        do {
            try await owned.start(modelURL: fixture.directory.appendingPathComponent("model.gguf"))
            let response = try await owned.request(
                path: "/v1/chat/completions", body: Data("{\"input\":\"hello\"}".utf8))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: response) as? [String: Any])
            let echo = try XCTUnwrap(object["echo"] as? [String: String])
            XCTAssertEqual(echo["input"], "hello")
            await owned.stop()
            XCTAssertTrue(listener.isOpen, "Stopping an owned server must preserve another application's listener")
            let released = try LoopbackListener(port: fallbackPort)
            released.close()
            do {
                _ = try await owned.request(path: "/v1/chat/completions", body: Data())
                XCTFail("Stopped server accepted a request")
            } catch GGUFRuntimeError.serverUnavailable {}
        } catch {
            await owned.stop()
            throw error
        }
    }

    func testApplicationTerminationStopsOnlyOwnedServers() async throws {
        let fixture = try ServerFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        let listener = try LoopbackListener()
        defer { listener.close() }
        let reservation = try LoopbackListener()
        let port = reservation.port
        reservation.close()
        let server = LocalLlamaServer(executableURL: fixture.executable, ports: [port])
        try await server.start(modelURL: fixture.directory.appendingPathComponent("model.gguf"))
        LocalLlamaServer.shutdownAll()
        XCTAssertTrue(listener.isOpen)
        let released = try LoopbackListener(port: port)
        released.close()
        await server.stop()
    }

    func testStoppingDuringStartupRejectsLateReadinessAndReleasesPort() async throws {
        let fixture = try ServerFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        let reservation = try LoopbackListener()
        let port = reservation.port
        reservation.close()
        let server = LocalLlamaServer(executableURL: fixture.executable, ports: [port])
        let startup = Task {
            try await server.start(modelURL: fixture.directory.appendingPathComponent("delayed.gguf"))
        }
        try await Task.sleep(for: .milliseconds(250))
        await server.stop()
        do {
            try await startup.value
            XCTFail("A stopped startup became ready")
        } catch is CancellationError {}
        let released = try LoopbackListener(port: port)
        released.close()
    }
}

private struct CacheFixture {
    let directory: URL
    let model: GGUFModel
    let content = Data("GGUF cache fixture".utf8)
    let blob: URL
    let snapshot: URL

    init(root: URL? = nil, model: GGUFModel = GGUFModel(repository: "test/fixture", filename: "fixture.gguf")) throws {
        self.model = model
        directory = root ?? FileManager.default.temporaryDirectory.appendingPathComponent(
            "VibingSpeech-cache-\(UUID().uuidString)")
        let hash = SHA256.hash(data: content).map { String(format: "%02x", $0) }.joined()
        let commit = String(repeating: "a", count: 40)
        let repository = directory.appendingPathComponent("models--" + model.repository.replacingOccurrences(of: "/", with: "--"))
        blob = repository.appendingPathComponent("blobs/\(hash)")
        snapshot = repository.appendingPathComponent("snapshots/\(commit)/\(model.filename)")
        try FileManager.default.createDirectory(at: blob.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: snapshot.deletingLastPathComponent(), withIntermediateDirectories: true)
        try content.write(to: blob)
        try FileManager.default.createSymbolicLink(atPath: snapshot.path, withDestinationPath: "../../blobs/\(hash)")
        try FileManager.default.createDirectory(
            at: repository.appendingPathComponent("refs"), withIntermediateDirectories: true)
        try Data(commit.utf8).write(to: repository.appendingPathComponent("refs/main"))
    }
}

private struct ServerFixture {
    let directory: URL
    let executable: URL

    init(version: String = "1.2.0") throws {
        guard FileManager.default.isExecutableFile(atPath: "/usr/bin/python3") else {
            throw XCTSkip("Python 3 is required for the local HTTP process fixture")
        }
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            "VibingSpeech-server-\(UUID().uuidString)")
        executable = directory.appendingPathComponent("fake-llama")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let script = """
            #!/usr/bin/python3
            import http.server
            import json
            import pathlib
            import sys
            import time
            args = sys.argv
            if '--version' in args:
                print('version: \(version)')
                sys.exit(0)
            count = 0
            port = int(args[args.index('--port') + 1])
            key = args[args.index('--api-key') + 1]
            model = args[args.index('--model') + 1]
            if 'delayed' in model:
                time.sleep(5)
            class Handler(http.server.BaseHTTPRequestHandler):
                def do_GET(self):
                    self.respond({'data': [{'id': 'vibingspeech'}]})
                def do_POST(self):
                    data = self.rfile.read(int(self.headers.get('Content-Length', 0)))
                    if '--mmproj' in args:
                        global count
                        count += 1
                        assert self.path == '/v1/chat/completions'
                        assert self.headers['Content-Type'] == 'application/json'
                        assert args[args.index('--mmproj') + 1].endswith('mmproj-cohere-transcribe-2.0-nano-Q8_0.gguf')
                        assert b'private hint' not in data
                        if count == 3:
                            pathlib.Path(__file__).with_name('processing').touch()
                            time.sleep(5)
                        task = json.loads(data)['messages'][0]['content']
                        text = {'<|clean|><|ja|>': 'テスト', '<|verbatim|><|unklang|>': 'Hello'}[task]
                        self.respond({'choices': [{'message': {'content': text + str(count)}, 'finish_reason': 'stop'}]})
                    else:
                        self.respond({'echo': json.loads(data)})
                def respond(self, body):
                    if self.headers.get('Authorization') != 'Bearer ' + key:
                        self.send_response(401)
                        self.end_headers()
                        return
                    self.send_response(200)
                    self.send_header('Content-Type', 'application/json')
                    self.end_headers()
                    self.wfile.write(json.dumps(body).encode())
                def log_message(self, *args):
                    pass
            server = http.server.HTTPServer(('127.0.0.1', port), Handler)
            server.serve_forever()
            """
        try Data(script.utf8).write(to: executable)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: executable.path)
    }
}

private final class LoopbackListener {
    let port: UInt16
    private var descriptor: Int32
    var isOpen: Bool { descriptor >= 0 && fcntl(descriptor, F_GETFD) != -1 }

    init(port: UInt16 = 0) throws {
        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        guard descriptor >= 0 else { throw GGUFRuntimeError.noAvailablePort }
        var reuse: Int32 = 1
        _ = setsockopt(descriptor, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size))
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0, listen(descriptor, 1) == 0 else {
            Darwin.close(descriptor)
            throw GGUFRuntimeError.noAvailablePort
        }
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let result = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(descriptor, $0, &length) }
        }
        guard result == 0 else {
            Darwin.close(descriptor)
            throw GGUFRuntimeError.noAvailablePort
        }
        self.port = UInt16(bigEndian: address.sin_port)
        self.descriptor = descriptor
    }

    func close() {
        if descriptor >= 0 { Darwin.close(descriptor) }
        descriptor = -1
    }

    deinit { close() }
}
