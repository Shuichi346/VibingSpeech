<table>
  <thead>
    <tr>
      <th style="text-align:center"><a href="README_ja.md">日本語</a></th>
      <th style="text-align:center"><a href="README.md">English</a></th>
    </tr>
  </thead>
</table>

# VibingSpeech

VibingSpeech is a menu bar dictation app for Apple Silicon Macs. Press a global hotkey to record, then stop to paste the transcript at the cursor in your active app.

Speech recognition and optional text editing run on your Mac. On first launch, VibingSpeech downloads the default Granite Speech model. It downloads other models as you select them or use their features.

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Build and run](#build-and-run)
- [Usage](#usage)
- [Models](#models)
- [Privacy and model lifecycle](#privacy-and-model-lifecycle)
- [Screenshots](#screenshots)
- [Testing](#testing)
- [Release archive and signing](#release-archive-and-signing)
- [Troubleshooting](#troubleshooting)
- [Project structure](#project-structure)
- [License](#license)

## Features

- Tap the recording hotkey to start and stop, or hold it while speaking. Press Escape to cancel.
- Choose a microphone independently of the macOS default, including when Bluetooth headphones are used for playback.
- Review an optional live transcript above the compact recording overlay. Final text is pasted once after recording stops.
- Apply typo correction, bullet-point formatting, or a custom instruction with optional local Text Processing.
- Give Qwen3-ASR vocabulary hints for names and technical terms through Hotwords.
- Choose how Cohere Transcribe 2.0 and Nano handle fillers and repetitions.
- Search transcription history and copy either edited text or the original ASR result. Choose how long history is retained.
- Configure appearance, Launch at Login, sound feedback, and idle model unloading.

## Requirements

- An **Apple Silicon Mac** running **macOS 26.0 or later**. Intel Macs are unsupported.
- Xcode with Swift 6.2 or later. Development was verified with Xcode 27.3 and Swift 6.4.4.
- Microphone permission for recording and Accessibility permission for global hotkeys and cross-app paste.
- Internet access for initial dependency and model downloads, plus disk space for the selected models.
- `llama` for Cohere or optional Text Processing. Cohere requires [llama.cpp 1.2.0](https://github.com/ggml-org/llama.cpp/releases/tag/v1.2.0) or later. Update older Homebrew installations with `brew upgrade llama.cpp`. If `llama` is missing, the app runs `curl -LsSf https://llama.app/install.sh | sh`. An existing installation is used without replacement.

## Build and run

Clone or download this repository. Run the following command from its root.

```sh
./script/build_and_run.sh --verify
```

The script stops any running VibingSpeech process, builds the Debug app through `VibingSpeech.xcodeproj` with ad-hoc signing, verifies the app and native framework signatures, launches it, and checks that it stays running for five seconds. Build products are stored in `DerivedData/`. The Xcode project is the primary build entry point. The local Swift package supplies the native ASR wrapper.

Debug and Release keep Hardened Runtime enabled. Ad-hoc signatures have no Team ID, so the app includes the Disable Library Validation entitlement to load its bundled `CTranscribe.framework`.

Build scripts select the netrc package authorization provider to avoid Keychain prompts when fetching public dependencies.

Use `./script/build_and_run.sh` for a normal launch, or pass `--logs`, `--telemetry`, or `--debug` for diagnostics.

## Usage

1. Launch VibingSpeech and allow microphone access.
2. Enable it in **System Settings → Privacy & Security → Accessibility**.
3. In **Home**, choose a microphone and **Final ASR Model**. Wait for model preparation to finish.
4. Place the cursor in a text field, for example in Notes. Tap **Right Option**, speak, then tap it again to stop and paste the result.

Choose **Right Option** (default) or **Left Control** under **Home → Recording Hotkey**. You can also hold the key while speaking and release it to stop. Press **Escape** to cancel recording or processing.

### Choose a transcription model

**Home → Final ASR Model** selects the model that runs after recording stops. Scroll down in Home if the menu is out of view.

| Model | What you can configure |
| --- | --- |
| Granite Speech 5.0 (default) | Transcribes without language or vocabulary hints. |
| Qwen3-ASR 1.7B | Add names or product terms in **Hotwords**. Only this model receives vocabulary hints. |
| Cohere Transcribe 2.0 / Nano | Use **Other → Cohere Transcript Style** to control how the model handles fillers and repetitions. |

Set **Language** to Auto, English, Japanese, or Chinese. The selection applies to Qwen3-ASR, Cohere, and live review.

Enable **Live Transcription** to see a draft from Nemotron 3.5 above the recording panel. On first use, recording starts after the roughly 750 MB model finishes downloading and loading. The draft is for review only. When you stop, the final model transcribes the complete recording and VibingSpeech pastes the result once.

### Cohere Transcript Style

The menu is always available in **Other**. Both Cohere models share the setting across launches. It applies only to final Cohere transcription and leaves live review unchanged.

| Option | Behavior |
| --- | --- |
| **DEFAULT** (initial selection) | Uses the model default, currently VERBATIM on both models. |
| **VERBATIM** | Asks Cohere to keep fillers such as “um” and repeated words. |
| **CLEAN** | Asks Cohere to reduce fillers and repetitions. |

CLEAN works with Text Processing turned off. Results vary by recording. CLEAN can retain some false starts, and VERBATIM can omit repeated sentences.

### Edit and review dictations

Enable **Home → Text Processing (LLM)** to edit the final transcript once before pasting.

- **Fix Typos** makes minimal spelling and punctuation corrections while preserving meaning.
- **Bullet Points** summarizes ideas in spoken order and keeps enumerated items separate.
- **Custom** uses the instruction you enter.

For the two built-in presets, **Language** also sets the output language. Auto follows the detected language when available, otherwise the language of the transcript. If editing fails, VibingSpeech pastes the original transcript and displays an error.

In **History**, you can search and copy the edited text and the original transcript separately. Closing the main window keeps VibingSpeech in the menu bar. Choose **Show Window** to reopen it.

## Models

Download sizes are per model. For example, dictating with Granite Speech alone requires about 520 MB of model files.

| Purpose | Model | Format | Runtime | Approximate download |
| --- | --- | --- | --- | --- |
| Final ASR, default | [Granite Speech 5.0 470M TurboCTC](https://huggingface.co/vladers/granite-speech-5.0-470m-turboctc-GGUF) | GGUF Q8_0 | transcribe.cpp | 520 MB |
| Final ASR | [Qwen3-ASR 1.7B](https://huggingface.co/handy-computer/Qwen3-ASR-1.7B-gguf) | GGUF Q8_0 | transcribe.cpp | 2.2 GB |
| Final ASR | [Cohere Transcribe 2.0](https://huggingface.co/ggml-org/cohere-transcribe-2.0-GGUF) | GGUF Q8_0 | llama.cpp | 2.27 GB |
| Final ASR | [Cohere Transcribe 2.0 Nano](https://huggingface.co/ggml-org/cohere-transcribe-2.0-nano-GGUF) | GGUF Q8_0 | llama.cpp | 473 MB |
| Live review | [Nemotron 3.5 ASR Streaming 0.6B](https://huggingface.co/handy-computer/nemotron-3.5-asr-streaming-0.6b-gguf) | GGUF Q8_0 | transcribe.cpp | 750 MB |
| Optional Text Processing | [Qwen3 4B Instruct 2507](https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF) | GGUF Q4_K_M | llama.cpp, non-thinking | 2.5 GB |

Cohere download sizes include the decoder and audio encoder (`mmproj`), both Q8_0 from the same revision. For these Cohere models, llama.cpp 1.2.0 accepts up to 35 seconds of audio per request. For longer recordings, VibingSpeech splits near a quiet point between 30 and 35 seconds and joins all results in order. Words spanning a boundary may be misrecognized. Granite and Qwen3-ASR still receive the entire recording in a single call.

<details>
<summary>GGUF filenames and runtime details</summary>

- `granite-speech-5.0-470m-turboctc-Q8_0.gguf`
- `Qwen3-ASR-1.7B-Q8_0.gguf`
- `cohere-transcribe-2.0-Q8_0.gguf` + `mmproj-cohere-transcribe-2.0-Q8_0.gguf`
- `cohere-transcribe-2.0-nano-Q8_0.gguf` + `mmproj-cohere-transcribe-2.0-nano-Q8_0.gguf`
- `nemotron-3.5-asr-streaming-0.6b-Q8_0.gguf`
- `Qwen3-4B-Instruct-2507-Q4_K_M.gguf`

Text Processing uses the non-thinking-only Instruct 2507 model with `temperature=0.7`, `top_p=0.8`, `top_k=20`, `min_p=0.0`, `presence_penalty=0.0`, and `repeat_penalty=1.0` (llama.cpp’s name for repetition penalty). Output is capped at 16,384 tokens. No thinking-mode switch is needed. See the [model’s recommended settings](https://huggingface.co/Qwen/Qwen3-4B-Instruct-2507#best-practices).

Qwen3-ASR must use the **handy-computer** conversion. The ggml-org conversion has a different layout intended for llama.cpp and is not interchangeable with this transcribe.cpp model.

Granite, Qwen3-ASR, and live Nemotron use the checksum-verified transcribe.cpp `v0.6.0` XCFramework. Nemotron uses the linked handy-computer conversion with 240 ms of lookahead. The official NVIDIA GGUF has a different architecture and cannot be substituted.

</details>

## Privacy and model lifecycle

Audio transcription and text editing run on your Mac. Model downloads and the optional llama installer require network access.

- **Clipboard** — VibingSpeech temporarily puts the result on the system clipboard to paste it. It restores the previous contents if the clipboard still holds the inserted text.
- **History** — Choose Forever (default), One Week, One Day, or Never in **History → Save History**. Shortening retention removes expired entries. **Choosing Never also deletes existing history.**
- **Storage** — History and Hotwords are stored in `~/Library/Application Support/VibingSpeech/`.

GGUF files use the shared `~/.cache/huggingface/hub` snapshots/blobs cache with SHA-256 verification. These public models need no token entry in the app. Existing credentials from `HF_TOKEN` or the Hugging Face token file are honored. `HF_TOKEN_PATH` and `HF_HOME` can locate that token file.

Cohere and Text Processing each start a separate llama server on `127.0.0.1` with distinct private API keys and ports. They try ports **49271, 49283, 49307, 49319, 49331, and 49349**, avoiding llama defaults and leaving other applications' servers untouched.

**Other → Model Auto-Unload** accepts 1–60 minutes or Off. The default is five minutes. During standby, ASR stays loaded along with the LLM if Text Processing is enabled. At the configured timeout, ASR models unload and all app-owned llama servers stop. Models load again when needed for the next recording. Setting the delay to Off disables this idle timeout. Switching models or canceling dictation stops the Cohere server. Disabling or canceling Text Processing stops its server. Quitting the app stops both. Downloaded cache files remain available for later use.

## Screenshots

**Home** — set the hotkey, microphone, live review, text editing, language, and final model. This example shows Qwen3-ASR selected.

<img src="githubreadme/ui-home-2026-11-25.png" alt="Home with Right Option hotkey, System Default microphone, Live Transcription, Text Processing, and Qwen3-ASR selection" width="480">

<details>
<summary>Hotwords, History, and Other settings</summary>

**Hotwords** — add vocabulary hints for Qwen3-ASR. Granite and Cohere do not receive these hints.

<img src="githubreadme/ui-hotwords-2026-11-25.png" alt="Hotwords entry field and explanation that Granite CTC does not support hints" width="480">

**History** — choose retention, search dictations, and copy edited or original text.

<img src="githubreadme/ui-history-2026-11-25.png" alt="History with Forever retention, search, LLM edits, and expanded original ASR text" width="480">

**Other** — set the appearance, Cohere transcript style, model idle timeout, and Launch at Login.

<img src="githubreadme/ui-other-2026-12-17.png" alt="Other settings with Cohere Transcript Style set to DEFAULT, Model Auto-Unload set to five minutes, and Launch at Login enabled" width="480">

</details>

## Testing

Run the app unit tests with the normal ad-hoc signature. The default suite requires no models or microphone.

```sh
xcodebuild -project VibingSpeech.xcodeproj \
  -packageAuthorizationProvider netrc \
  -scheme VibingSpeech \
  -configuration Debug \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath /tmp/VibingSpeech-Tests \
  -parallel-testing-enabled NO \
  -only-testing:VibingSpeechTests \
  test
```

The temporary build location avoids the macOS Documents access prompt encountered when XCTest loads the embedded native framework from a repository under Documents. The shared test action passes `--ui-testing` to keep startup independent of model downloads and microphone hardware.

App tests cover settings persistence, Cohere style and language selection, splitting long recordings, prompt construction, ordered live audio delivery, history retention and recovery, verified GGUF caching, and local server authentication and shutdown.

- Local server fixtures require `/usr/bin/python3`.
- The microphone test runs only when `VIBINGSPEECH_TEST_MICROPHONE_UID` identifies an input device.
- UI automation requires a trusted macOS development-signing identity. The command above runs only the unit-test target.

Run the native streaming package tests separately.

```sh
swift test --package-path Packages/TranscribeRuntime --disable-keychain
```

The package tests cover model-free lifecycle checks and real-model streaming integration. The real-model checks are optional. Set `VIBINGSPEECH_TEST_NEMOTRON_GGUF` to the compatible Q8_0 file and `VIBINGSPEECH_TEST_NEMOTRON_PCM` to mono 16 kHz little-endian float32 PCM. Without those fixtures, only the model-free checks run.

## Release archive and signing

Run the archive script from the repository root.

```sh
./script/archive.sh
```

The script replaces its previous outputs at `build/VibingSpeech.xcarchive` and `build/VibingSpeech.app`. It builds for arm64, signs nested code before the app using **ad-hoc signing** (`--sign -`), enables Hardened Runtime, and preserves the Audio Input and Disable Library Validation entitlements. It verifies the signature, runtime flag, both required entitlements, and embedded Version/Build against Xcode settings.

Change the app version through `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `VibingSpeech.xcodeproj`. Keep the corresponding `Info.plist` placeholders intact. This workflow creates an ad-hoc signed local bundle. It does not perform Developer ID signing or notarization.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| Hotkey or paste does not work | Enable Accessibility access, then use **Retry Hotkey Setup** in Home. |
| Selected microphone is unavailable | Reconnect it or select another input, then start a new recording. Device selection is applied at recording start. |
| Cohere cannot load | Check that `llama --version` reports 1.2.0 or later. The first download includes both the decoder and audio encoder. |
| Text Processing cannot start | Check the status message and that `llama` is installed and supports Qwen3 Instruct 2507. If the installed version is too old, update it manually. |
| All inference ports are occupied | Free one of the listed ports or close another VibingSpeech instance, then retry. |
| Models unload while the app is idle | Adjust **Other → Model Auto-Unload**, or set it to Off. |
| A very brief recording produces no text | Recordings shorter than 800 samples at 16 kHz (50 ms) are discarded. |
| CTranscribe module error after a runtime upgrade | Clean the Xcode build or rebuild with a fresh Derived Data directory. |
| XCTest waits before app startup | Use the temporary derived-data location in the Testing command. |

## Project structure

| Path | Responsibility |
| --- | --- |
| `VibingSpeech.xcodeproj` | Primary app, unit-test, and UI-test targets |
| `VibingSpeech/App` | App lifecycle and recording coordinator |
| `VibingSpeech/Services` | Microphone capture, ASR, llama server, model downloads, permissions, and paste |
| `VibingSpeech/Persistence` | Settings, history journal, and Hotwords |
| `VibingSpeech/Views` | SwiftUI screens and recording overlays |
| `Packages/TranscribeRuntime` | Native transcribe.cpp model ownership, inference, and cancellation |
| `script` | Build/run and release archive entry points |

The app uses SwiftUI, AppKit, Core Audio, AVFoundation, Carbon, and ServiceManagement.

## License

VibingSpeech is [MIT licensed](LICENSE). Libraries and model weights have their own licenses. Review them separately. Bundled transcribe.cpp notices are in [TranscribeThirdPartyNotices.txt](VibingSpeech/Resources/TranscribeThirdPartyNotices.txt).
