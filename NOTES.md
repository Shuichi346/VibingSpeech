# Notes

## 2026-12-17

- The requested ggml-org Cohere 2.0 conversions use split `cohere_asr_v2` files. Both the decoder and the matching `mmproj` must use Q8_0 from one revision. Their combined sizes are 2,266,058,336 bytes and 473,021,024 bytes for Nano. The shared cache verifies both before publishing the revision. Granite remains the default and Hotwords remain Qwen3-ASR only.
- The [llama.cpp 1.2.0 transcription endpoint](https://github.com/ggml-org/llama.cpp/blob/v1.2.0/common/chat.cpp#L957-L962) forces Verbatim. `CohereTranscriber.swift` instead sends in-memory PCM16 WAV to `/v1/chat/completions` with a system turn containing the style token followed by the language token (`<|unklang|>` for Auto). Persist DEFAULT, VERBATIM and CLEAN separately. Missing or unknown preferences select DEFAULT. Both Cohere templates map DEFAULT and VERBATIM to `<|verbatim|>` and CLEAN to `<|clean|>`. Never send a literal default token.
- The [1.2.0 server](https://github.com/ggml-org/llama.cpp/blob/v1.2.0/tools/server/server-context.cpp#L5380-L5384) rejects multiple encoder chunks. The [Cohere encoder limit](https://github.com/ggml-org/llama.cpp/blob/v1.2.0/tools/mtmd/models/models.h) is 35 seconds. Split longer clips at the quietest 100 ms window in the last five seconds and retain every sample. Keep one style throughout and join only after all requests succeed. Words can span a split.
- In synthetic Japanese speech tests, Clean retained some repetitions and corrections. For nine repetitions, the full model returned eight identical sentences even in Verbatim and Nano returned nine. Both models preserved a distinct final sentence in a 45.49-second recording. The response lacks a detected language, so optional Text Processing follows the input text in Auto.
- [transcribe.cpp 0.6.0](https://github.com/handy-computer/transcribe.cpp/pull/318) changed the ABI hash. The arm64 run parameters grew from 104 to 112 bytes. Rebuild the Swift wrappers with matching headers and binaries. If a stale CTranscribe module map blocks compilation, clean the target or use fresh derived data. The new native Cohere conversion differs from the requested ggml-org pair. The native runtime is used for Granite, Qwen3-ASR and Nemotron. The checksum and third-party notices include the current release and miniz.
- Keep Cohere Transcript Style editable in Other even when another model is selected. Only the dedicated Cohere ASR server uses the saved style. It runs independently of optional Text Processing. `GGUFRuntimeTests.testCohereUsesPairedSnapshotAndStopsOnCancellation` covers model pairing and shutdown.

## 2026-11-25

- Qwen3 4B Instruct 2507 Q4_K_M preserved names and questions better than the smaller model in Japanese dictation checks. Instruct 2507 has no thinking mode. `CoreTests.testTextProcessingSendsNonThinkingQwenTextRequest` checks the model, sampling parameters, output cap and absence of `chat_template_kwargs`.
- Examples and extra inference passes add dictation latency. Keep built-in prompts short. Fix Typos should preserve questions, unclear words and correct text. Bullet Points should keep enumerated items in order and retain a heading only for an explicitly introduced list. Preserve Custom prompts.
- `BulletPointFormatter` in `VibingSpeech/Support/Formatters.swift` normalizes markers and spacing only for Bullet Points. It preserves headings before marked lists and prefixes plain note lines without inferring items or rewriting words. `CoreTests` covers plain notes and mixed markers with a heading. Real-model grouping and headings can still vary.
- The signed app and CTranscribe framework both had ad-hoc signatures with no Team ID. Hardened Runtime library validation still rejected the framework with dyld's "different Team IDs" error; signing-disabled builds had missed this failure. The shared app entitlements now include `com.apple.security.cs.disable-library-validation` alongside Audio Input while retaining Hardened Runtime. `script/build_and_run.sh` uses the project's existing ad-hoc signing settings, verifies app/framework signatures, and requires five seconds of continued execution. `script/archive.sh` rejects signed output missing either required entitlement.
- Live model preparation happens before microphone capture begins. `AppCoordinator.liveModelIsLoading` drives the Home activity panel and is cleared with `defer`, including canceled startup; this keeps a first-use Nemotron download visible without changing the compact recording panel.
- A literal `auto` previously failed native language validation. `GGUFStreamingTranscriber` maps it to a null C language pointer for Nemotron's multilingual prompt and passes explicit locales unchanged. The package's `StreamingTests.swift` covers Japanese, Auto, tail flushing and cancellation followed by restart with a real model.
- Native live ASR uses `GGUFStreamingTranscriber` with a persistent Nemotron 3.5 session, explicit locale or `auto`, and trained R=3 (240 ms lookahead). Audio delivery remains ordered; finalize flushes the final buffered audio, while cancellation aborts/drains before reset or unload. The live snapshot is review-only and never supplies final paste/history/LLM text.
- The NVIDIA GGUF inspected for Nemotron reported architecture `asr`, which the bundled loader rejected. Use the compatible handy-computer `parakeet` conversion for Metal streaming.
- Native snapshots replace both committed and tentative text. Appending revisions duplicates words, and inserting spaces at the boundary breaks Japanese text. See `CoreTests.testNativeLiveSnapshotsReplaceTentativeTextAndResetWithoutAddingSpaces`.
- The live-enabled preference is independent of model selection. Unknown model settings fall back to the default without migration. Preserve model identifiers in history and leave shared cache files intact.
- A SwiftPM binary-artifact fetch attempted to access saved GitHub credentials and caused a Keychain prompt despite using public dependencies. Xcode build/archive invocations now explicitly select the netrc authorization provider, and standalone SwiftPM verification disables Keychain access. No saved credentials or global Git configuration were changed.

## 2026-11-24

- Xcode embeds the dynamic `CTranscribe.framework` from `Packages/TranscribeRuntime`. Keep `REMOVE_HEADERS_FROM_EMBEDDED_BUNDLES=NO` because stripping headers breaks the framework's ad-hoc resource seal in unsigned Debug builds. Serialize native operations off the main actor and abort and drain inference before releasing sessions or models.
- The split ggml-org Qwen encoder and decoder use llama.cpp's qwen3vl layout. The native runtime needs the monolithic handy-computer Qwen3-ASR Q8_0 file. The vladers Granite model supports Japanese, unlike the older English-only conversion. Granite exposes neither prompt hints nor detected language.
- `LocalLlamaServer` in `VibingSpeech/Services/GGUFRuntime.swift` uses private keys and nondefault loopback ports. A successful response alone cannot establish server ownership. Readiness also requires a 401 for an invalid key and a running child process. Only stop owned processes and wait for termination.
- XCTest hosts under Documents previously stalled in dyld during macOS file access checks. Using derived data under `/tmp` resolved that stall. Keep test startup isolated with `--ui-testing` and XCTest detection. UI automation separately requires a trusted development-signing identity.

## 2026-09-05

- Reproduced external Apple headset microphone failure with SAudio Bluetooth input/output selected in macOS: `AudioUnitSetProperty` selected the 48 kHz external microphone, but AVAudioEngine initialization restored the 16 kHz Bluetooth aggregate and failed with `-10868`. Removing `prepare()` worked in a synchronous probe but still failed or captured silence in the actual asynchronous recorder, so that workaround was rejected.
- Replaced the recorder's AVAudioEngine with an input-only AUHAL following [Apple TN2091](https://developer.apple.com/library/archive/technotes/tn2091/_index.html). Explicit UIDs and the current default input resolve independently of playback; the existing persistent 16 kHz converter, RMS updates, and ordered live delivery remain in use. Teardown disposes the audio unit before closing/draining the sample collector.
- With Bluetooth connected, switching external/default/external inputs reproduced matching live and final samples and allowed cancel/restart. To exercise the hardware regression in `CoreTests.testHardwareMicrophoneSwitchingAndLiveDrain`, set `VIBINGSPEECH_TEST_MICROPHONE_UID` and grant the test host microphone access.

## 2026-08-20

- Recording now enters a cancellable `starting` phase before asynchronous setup, waits for any idle-unload task to finish, and uses an operation identifier to prevent canceled setup, ASR, or LLM work from restoring UI state or committing a result.
- `MicrophoneAudioTap` now owns one `AVAudioConverter` for the recording session. `MicrophoneRecorder.stop()` and `cancel()` finish the tap and drain `LiveSampleDelivery` before live ASR is stopped or canceled, preserving capture order and final buffered audio.
- `ASRContextBuilder` deduplicates hotwords, bounds lengths, collapses whitespace and neutralizes control-token delimiters. Only final Qwen3-ASR accepts these hints. See `CoreTests.testASRContextBuilderDeduplicatesCapsAndNeutralizesControlTokens`.
- History persistence moved off `MainActor` into `HistoryStorage`. Existing JSON arrays migrate to an append-only JSON Lines journal, word counts are repaired during load, timed retention is enforced after launch and as records age, and malformed files are preserved before new data is written.
- Hotword multi-row deletion now captures record identifiers before mutating the collection, and malformed hotword files are preserved with collision-resistant names instead of being overwritten.

## 2026-08-09

- `script/archive.sh` now resolves both Xcode settings before archiving and rejects a copied `.app` whose embedded Version or Build differs. `Info.plist` continues to expand `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` into the bundle version keys.

## 2026-05-30

- Save History previously applied retention only when saving a new record; changing the dropdown to One Day, One Week, or Never did not immediately prune visible/persisted history. `HistoryRepository.applyRetention(_:)` now applies dropdown changes immediately, and `.never` removes the persisted file.
- Invalidate stale ASR load completions when switching or unloading models so a late result cannot replace the current selection or restore a model after idle unload.
- Text Processing load requests are now coalesced and canceled on disable/idle unload to avoid duplicate LLM loads and stale ready-state updates.

## 2026-05-25

- The compact 150 x 33 recording overlay remains the anchor, and the live transcript uses a separate bottom-centered pop-up above it only while recording.
- The processing-state spinner in `RecordingOverlayView` was centered inside the compact capsule with a fixed-width `ZStack`, while the recording-state icon and waveform layout stayed unchanged.

## 2026-05-23

- A login launch could leave the process running without a menu-bar item, hotkey, permission flow or model loading. An `LSUIElement` app can start without opening a window, so `ContentView.task` might never run. The app delegate owns `AppCoordinator` and calls `startup()` from `applicationDidFinishLaunching(_:)`.
- The menu-bar Show Window path now handles the case where startup has run but the main SwiftUI window has not yet been registered by discovering a suitable `NSApp.windows` entry and registering it before showing.

## 2026-05-22

- Successful `SMAppService.mainApp.register()` did not guarantee startup at login. Re-signing the archive had dropped Hardened Runtime. Sign nested components before the app with `--options runtime` and verify the final `runtime` flag with `codesign -dvv`.
- After Hardened Runtime was added to the archive signature, the microphone permission prompt stopped appearing because the app signature did not include the Audio Input entitlement. The project now signs with `com.apple.security.device.audio-input`, and `script/archive.sh` passes the same app entitlements when it re-signs the archived bundle.

## 2026-05-21

- Sidebar navigation rows missed clicks in empty row space because the custom plain `Button` hit area followed the label content. `SidebarRow` now fills the available width and uses a rectangular `contentShape` while keeping the existing visual highlight.
- Appearance mode changes previously relied on SwiftUI `.preferredColorScheme`, which did not clear AppKit window appearance when returning from Dark to System and did not affect AppKit-owned surfaces such as the recording overlay panel, menu bar item, or alerts. `AppCoordinator` now drives a single `AppearanceService` that maps `SettingsStore.appearanceMode` to `NSApp.appearance`, and `ContentView` no longer applies a separate preferred color scheme.
- The Other footer previously mentioned only ASR even when idle unload also stopped Text Processing. Keep the footer aligned with the enabled services in standby.

## 2026-05-20

- Added the Other sidebar settings screen with a persisted `modelUnloadDelayMinutes` value. `0` disables idle unloading, the default is 5 minutes, and the maximum is 60 minutes.
- History offers separate copy actions for edited and original text. Store `originalASRText` on every successful LLM result, even if it matches `finalText`. Unprocessed records use `finalText` as the transcription.
- The LLM loading panel originally stayed visible because views read `coordinator.textProcessing.isLoading` without directly observing the nested `TextProcessingService`; `ModelActivityPanel` and `SettingsCard` now receive it as an `@ObservedObject`.
- The menu-bar Show Window action failed after closing the main window because `showMainWindow()` only searched `NSApp.windows` after SwiftUI had removed the window. `MainWindowController` now registers the `NSWindow`, intercepts close with `windowShouldClose`, hides it with `orderOut(nil)`, and restores it with `makeKeyAndOrderFront(nil)`.
- The main window was constrained to a fixed 760 x 560 SwiftUI content size through `AppLayout` and `.windowResizability(.contentSize)` in `VibingSpeech/App/VibingSpeechApp.swift`; detail pages remain scrollable inside that viewport instead of letting the window stretch horizontally.
- The sidebar collapse icon in `VibingSpeech/Views/ContentView.swift` now toggles between the full 146 pt navigation sidebar and a 46 pt restore rail. Keep both states available so users are not trapped after hiding navigation.
- The waveform now responds more strongly to speech by applying a small RMS noise floor and higher scaling in `MicrophoneRecorder.rmsLevel(for:)`, then using that normalized level as the primary bar-height driver in `WaveformView`.
- A capture callback inherited `@MainActor` isolation and crashed in `_swift_task_checkIsolatedSwift` on the audio thread. Keep the AUHAL callback and sample conversion outside the main actor. Copy samples out of the reusable render buffer before dispatching updates.
- `script/archive.sh` passes `ARCHS=arm64` to `xcodebuild` so the architecture applies to Swift package builds as well as the app target. Keep the Apple Silicon archive workflow.
- The generated archive and `.app` are arm64-only and are appropriate for Apple Silicon Macs. Developer ID distribution still requires a separate signed export and notarization flow.
