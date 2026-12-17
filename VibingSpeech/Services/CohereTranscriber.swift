import Foundation
import TranscribeRuntime

/// The ggml-org decoder and audio encoder run together in their own llama process.
struct CohereTranscriber: Sendable {
    let server: LocalLlamaServer
    private static let sampleRate = 16_000

    func load(_ variant: ASRModelVariant, cache: GGUFCache) async throws {
        guard let projectorFilename = variant.projectorFilename else { throw GGUFRuntimeError.invalidModel }
        try await server.checkCohereSupport()
        let model = GGUFModel(repository: variant.huggingFaceModelID, filename: variant.filename)
        let files = try await cache.download(model: model, projectorFilename: projectorFilename)
        guard let projector = files.projector else { throw GGUFRuntimeError.invalidModel }
        try Task.checkCancellation()
        try await server.start(modelURL: files.model, additionalArguments: ["--mmproj", projector.path])
    }

    func transcribe(
        samples: [Float], language: LanguageMode, style: CohereTranscriptStyle
    ) async throws -> ASRResult {
        var text = ""
        var remaining = samples[...]
        while !remaining.isEmpty {
            try Task.checkCancellation()
            let chunk = Self.nextChunk(remaining)
            let body = try Self.requestBody(chunk, language: language, style: style)
            try Task.checkCancellation()
            let part = try await server.completion(body: body)
            if !part.isEmpty {
                if !text.isEmpty && Self.needsSpace(before: part, language: language) { text += " " }
                text += part
            }
            remaining = remaining[chunk.endIndex...]
        }
        try Task.checkCancellation()
        return ASRResult(text: text, detectedLanguage: language.asrLanguageHint)
    }

    // llama.cpp 1.2 accepts one encoder chunk per request. Split near a quiet
    // point in the last five seconds, keeping every sample and a usable tail.
    static func nextChunk(_ samples: ArraySlice<Float>) -> ArraySlice<Float> {
        let limit = 35 * sampleRate
        guard samples.count > limit else { return samples }
        let window = sampleRate / 10
        let end = samples.startIndex + limit
        var split = end - 5 * sampleRate
        var lowestEnergy = Float.infinity
        for start in stride(from: split, to: end, by: window) {
            let energy = samples[start..<(start + window)].reduce(Float.zero) { $0 + $1 * $1 }
            if energy < lowestEnergy {
                lowestEnergy = energy
                split = start + window / 2
            }
        }
        return samples[..<split]
    }

    private static func needsSpace(before part: String, language: LanguageMode) -> Bool {
        switch language {
        case .japanese, .chinese: return false
        case .english: return true
        case .auto:
            guard let first = part.unicodeScalars.first else { return false }
            switch first.value {
            case 0x3000...0x30FF, 0x3400...0x9FFF, 0xFF00...0xFFEF: return false
            default: return true
            }
        }
    }

    // llama.cpp 1.2 hardcodes verbatim in the transcription endpoint. The
    // ggml-org chat template takes the style and language as its system turn.
    static func requestBody(
        _ samples: ArraySlice<Float>, language: LanguageMode, style: CohereTranscriptStyle
    ) throws -> Data {
        let languageToken = language.asrLanguageHint ?? "unklang"
        let task = "\(style.modelToken)<|\(languageToken)|>"
        let audio = ["format": "wav", "data": try wavData(samples).base64EncodedString()]
        let messages: [[String: Any]] = [
            ["role": "system", "content": task],
            ["role": "user", "content": [["type": "input_audio", "input_audio": audio]]]
        ]
        return try JSONSerialization.data(withJSONObject: [
            "model": "vibingspeech", "temperature": 0, "stream": false, "messages": messages
        ])
    }

    private static func wavData(_ samples: ArraySlice<Float>) throws -> Data {
        var body = Data(capacity: 44 + samples.count * 2)
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { body.append(contentsOf: $0) }
        }
        let byteCount = UInt32(samples.count * 2)
        body.append(contentsOf: "RIFF".utf8)
        append(36 + byteCount)
        body.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16))
        append(UInt16(1)) // Linear PCM
        append(UInt16(1)) // Mono
        append(UInt32(sampleRate))
        append(UInt32(sampleRate * 2))
        append(UInt16(2))
        append(UInt16(16))
        body.append(contentsOf: "data".utf8)
        append(byteCount)
        let pcm = try samples.map { sample -> Int16 in
            guard sample.isFinite else { throw GGUFTranscriptionError.invalidAudio }
            let clipped = min(1, max(-1, sample))
            return Int16(clamping: Int((clipped * 32768).rounded())).littleEndian
        }
        pcm.withUnsafeBytes { body.append(contentsOf: $0) }
        return body
    }
}
