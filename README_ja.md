<table>
  <thead>
    <tr>
      <th style="text-align:center"><a href="README_ja.md">日本語</a></th>
      <th style="text-align:center"><a href="README.md">English</a></th>
    </tr>
  </thead>
</table>

# VibingSpeech

VibingSpeech は Apple Silicon Mac 向けの音声入力アプリです。メニューバーに常駐し、ホットキーで録音を開始・停止すると、カーソルのある場所に文字起こし結果を貼り付けます。

音声認識と文章の整形は Mac 上で実行します。初回は既定の Granite Speech をダウンロードします。ほかのモデルは選択した機能に応じて取得します。

## 目次

- [機能](#features)
- [動作要件](#requirements)
- [ビルドと実行](#build-and-run)
- [使い方](#usage)
- [モデル](#models)
- [プライバシーとモデル管理](#privacy-and-model-lifecycle)
- [画面例](#screenshots)
- [テスト](#testing)
- [リリース用アーカイブと署名](#release-archive-and-signing)
- [トラブルシューティング](#troubleshooting)
- [プロジェクト構成](#project-structure)
- [ライセンス](#license)

<a id="features"></a>

## 機能

- 録音ホットキーの短押しで開始・停止、長押しで押している間だけ録音。Escape でキャンセル。
- macOS の既定とは別に入力マイクを選択。Bluetooth ヘッドホンで再生している場合も、選択したマイクを使用。
- コンパクトな録音パネルの上にライブ文字起こしを表示。確定テキストの貼り付けは停止後の一度だけ。
- ローカルの Text Processing で誤字修正、箇条書き化、カスタム指示による整形。
- Qwen3-ASR では Hotwords で固有名詞などの語彙ヒントを指定。
- Cohere Transcribe 2.0 と Nano では、フィラーや繰り返しの扱いを選択。
- 履歴の検索、整形後テキストと元の文字起こしのコピー、保存期間の指定。
- 外観、ログイン時の起動、操作音、アイドル時のモデル解放を設定。

<a id="requirements"></a>

## 動作要件

- **macOS 26.0 以降**を搭載した **Apple Silicon Mac**。Intel Mac は非対応です。
- Swift 6.2 以降を含む Xcode。開発時には Xcode 27.3／Swift 6.4.4 で確認しています。
- 録音用のマイク権限と、グローバルホットキー・アプリ間の貼り付け用のアクセシビリティ権限。
- 依存パッケージとモデルの初回ダウンロード用のネット接続、および選択したモデルを保存する空き容量。
- Cohere または Text Processing を使う場合は `llama`。Cohere には [llama.cpp 1.2.0](https://github.com/ggml-org/llama.cpp/releases/tag/v1.2.0) 以降が必要です。Homebrew で導入した旧版は `brew upgrade llama.cpp` で更新できます。未導入ならアプリが `curl -LsSf https://llama.app/install.sh | sh` を実行します。導入済みなら既存のものを使用します。

<a id="build-and-run"></a>

## ビルドと実行

リポジトリをクローンまたはダウンロードし、ルートで実行します。

```sh
./script/build_and_run.sh --verify
```

このスクリプトは起動中の VibingSpeech を停止し、`VibingSpeech.xcodeproj` から Debug アプリをアドホック署名付きでビルドします。アプリとネイティブフレームワークの署名を検証してから起動し、5秒間の稼働を確認します。出力先は `DerivedData/` です。アプリ本体は Xcode プロジェクトでビルドし、ローカル Swift パッケージはネイティブ ASR のラッパーを提供します。

Debug と Release の両方で Hardened Runtime を有効にしています。アドホック署名には Team ID がないため、内蔵の `CTranscribe.framework` を読み込めるよう Disable Library Validation entitlement を付与しています。

ビルドスクリプトはパッケージ認証に netrc を指定し、公開の依存関係を取得するときのキーチェーン確認を避けます。

通常起動には `./script/build_and_run.sh` を使用します。診断用に `--logs`、`--telemetry`、`--debug` も指定できます。

<a id="usage"></a>

## 使い方

1. VibingSpeech を起動し、マイクへのアクセスを許可します。
2. **システム設定 → プライバシーとセキュリティ → アクセシビリティ**で VibingSpeech を有効にします。
3. **Home** でマイクと **Final ASR Model** を選び、モデルの準備が完了するまで待ちます。
4. メモなどの入力欄へカーソルを置きます。**右 Option** を短押しして話し、もう一度短押しすると停止して結果を貼り付けます。

**Home → Recording Hotkey** で右 Option（既定）または左 Control を選べます。長押しなら、キーを離すと録音が止まります。録音や処理をキャンセルするには **Escape** を押します。

### 文字起こしの設定

**Home → Final ASR Model** で録音停止後に使うモデルを選びます。画面に項目が見えない場合は Home を下にスクロールしてください。

| モデル | 主な設定 |
| --- | --- |
| Granite Speech 5.0（既定） | 言語指定や語彙ヒントを使わずに文字起こしします。 |
| Qwen3-ASR 1.7B | **Hotwords** に人名や製品名を登録できます。語彙ヒントを使うのはこのモデルだけです。 |
| Cohere Transcribe 2.0 / Nano | **Other → Cohere Transcript Style** でフィラーや繰り返しの扱いを選べます。 |

**Language** は Auto、English、Japanese、Chinese から選べます。Qwen3-ASR、Cohere、ライブ表示に適用されます。

**Live Transcription** を有効にすると、録音中に Nemotron 3.5 が認識したテキストを録音パネルの上に表示します。初回は約750 MB のモデルを準備してから録音が始まります。ライブ表示は確認専用です。停止後に選択した確定モデルが録音全体を処理し、結果を一度だけ貼り付けます。

### Cohere Transcript Style

**Other** でいつでも変更できます。設定は通常版と Nano で共有し、次回起動時にも保持します。録音停止後の Cohere にのみ適用され、ライブ表示には影響しません。

| 選択肢 | 動作 |
| --- | --- |
| **DEFAULT**（初期値） | モデルの標準設定を使います。現在は両モデルとも VERBATIM と同じです。 |
| **VERBATIM** | 「ええと」などのフィラーや繰り返しを残すように指示します。 |
| **CLEAN** | フィラーや繰り返しを減らすように指示します。 |

CLEAN は Text Processing がオフでも使えます。録音によっては CLEAN でも言い直しが残ったり、VERBATIM でも同じ文の繰り返しが省かれたりします。

### 文章の整形と履歴

**Home → Text Processing (LLM)** を有効にすると、確定した文字起こしを一度だけ整形してから貼り付けます。

- **Fix Typos** は意味を保ちながら誤字や句読点を最小限修正します。
- **Bullet Points** は話した順に要点をまとめ、列挙した項目を分けます。
- **Custom** は入力した指示をそのまま使います。

Fix Typos と Bullet Points では、**Language** で出力言語も指定できます。Auto では検出言語に従い、検出できなければ原文の言語を使います。整形に失敗した場合は元の文字起こしを貼り付け、エラーを表示します。

**History** では、整形後のテキストと元の文字起こしを検索し、個別にコピーできます。メインウィンドウを閉じた後は、メニューバーの **Show Window** で再表示できます。

<a id="models"></a>

## モデル

必要なモデルは機能ごとにダウンロードされます。たとえば、Granite Speech だけで音声入力する場合は約520 MB です。

| 用途 | モデル | 形式 | 実行エンジン | ダウンロードの目安 |
| --- | --- | --- | --- | --- |
| 確定 ASR・既定 | [Granite Speech 5.0 470M TurboCTC](https://huggingface.co/vladers/granite-speech-5.0-470m-turboctc-GGUF) | GGUF Q8_0 | transcribe.cpp | 520 MB |
| 確定 ASR | [Qwen3-ASR 1.7B](https://huggingface.co/handy-computer/Qwen3-ASR-1.7B-gguf) | GGUF Q8_0 | transcribe.cpp | 2.2 GB |
| 確定 ASR | [Cohere Transcribe 2.0](https://huggingface.co/ggml-org/cohere-transcribe-2.0-GGUF) | GGUF Q8_0 | llama.cpp | 2.27 GB |
| 確定 ASR | [Cohere Transcribe 2.0 Nano](https://huggingface.co/ggml-org/cohere-transcribe-2.0-nano-GGUF) | GGUF Q8_0 | llama.cpp | 473 MB |
| ライブ表示 | [Nemotron 3.5 ASR Streaming 0.6B](https://huggingface.co/handy-computer/nemotron-3.5-asr-streaming-0.6b-gguf) | GGUF Q8_0 | transcribe.cpp | 750 MB |
| 任意の Text Processing | [Qwen3 4B Instruct 2507](https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF) | GGUF Q4_K_M | llama.cpp・非推論モード | 2.5 GB |

Cohere の容量は本体と音声エンコーダー（`mmproj`）の合計です。同じリビジョンの Q8_0 を組み合わせます。llama.cpp 1.2.0 でこの2モデルが一度に処理できる音声は最長35秒です。長い録音は30〜35秒の間で音量が小さい箇所を探して区切り、全区間の結果を順に連結します。区切りをまたぐ単語は誤認識されることがあります。Granite と Qwen3-ASR は従来どおり録音全体を一度に処理します。

<details>
<summary>GGUF ファイル名と実行エンジンの詳細</summary>

- `granite-speech-5.0-470m-turboctc-Q8_0.gguf`
- `Qwen3-ASR-1.7B-Q8_0.gguf`
- `cohere-transcribe-2.0-Q8_0.gguf` + `mmproj-cohere-transcribe-2.0-Q8_0.gguf`
- `cohere-transcribe-2.0-nano-Q8_0.gguf` + `mmproj-cohere-transcribe-2.0-nano-Q8_0.gguf`
- `nemotron-3.5-asr-streaming-0.6b-Q8_0.gguf`
- `Qwen3-4B-Instruct-2507-Q4_K_M.gguf`

Text Processing は非推論専用の Instruct 2507 モデルを使用します。設定は `temperature=0.7`、`top_p=0.8`、`top_k=20`、`min_p=0.0`、`presence_penalty=0.0`、`repeat_penalty=1.0`（llama.cpp での repetition penalty の名前）で、出力上限は 16,384 トークンです。推論モードを切り替える指定は不要です。[モデル推奨設定](https://huggingface.co/Qwen/Qwen3-4B-Instruct-2507#best-practices)に基づいています。

Qwen3-ASR は **handy-computer 版**を使用します。ggml-org 版は llama.cpp 向けの異なる構造のため、この transcribe.cpp 用モデルとは交換できません。

Granite、Qwen3-ASR、ライブ表示の Nemotron は、チェックサムで検証した transcribe.cpp `v0.6.0` の XCFramework を使用します。Nemotron は上記の handy-computer 版を使用し、240 ms 先の音声を参照します。NVIDIA 公式 GGUF はモデル構造が異なるため使えません。

</details>

<a id="privacy-and-model-lifecycle"></a>

## プライバシーとモデル管理

音声認識と文章整形は Mac 内で実行します。モデルのダウンロードと、必要な場合の llama インストールにはネット接続を使います。

- **クリップボード** — 貼り付けるテキストを一時的にクリップボードに置きます。貼り付け後も同じテキストが残っていれば、直前の内容を復元します。
- **履歴** — **History → Save History** で Forever（既定）、One Week、One Day、Never を選べます。保存期間を短くすると期限を過ぎた履歴が削除されます。**Never を選ぶと保存済みの履歴も削除されます。**
- **保存先** — 履歴と Hotwords は `~/Library/Application Support/VibingSpeech/` に保存します。

GGUF は共通の `~/.cache/huggingface/hub` に snapshots/blobs 形式で保存し、SHA-256 で検証します。公開モデルのため、アプリへのトークン入力は不要です。既存の `HF_TOKEN` または Hugging Face のトークンファイルを利用でき、`HF_TOKEN_PATH` と `HF_HOME` によるトークンファイルの指定にも対応します。

Cohere と Text Processing はそれぞれ異なるポートと専用の API キーを使い、個別の llama サーバーを `127.0.0.1` に起動します。標準ポートを避け、**49271、49283、49307、49319、49331、49349** の順に試します。他のアプリのサーバーへ接続したり、停止したりしません。

**Other → Model Auto-Unload** は 1〜60 分または Off に設定できます。既定は 5 分です。待機中は ASR を保持し、Text Processing が有効な場合は LLM も保持します。指定時間が経つと ASR モデルを解放し、アプリ専用の llama サーバーを停止します。次の録音で必要になったモデルは再読み込みします。Off にするとアイドル時の自動解放を無効にします。Cohere 用サーバーはモデル切り替えや録音・処理のキャンセル時にも停止します。Text Processing 用サーバーは無効化時や処理キャンセル時にも停止します。アプリ終了時は両方を停止します。ダウンロード済みのキャッシュは再利用のために残します。

<a id="screenshots"></a>

## 画面例

**Home** — ホットキー、マイク、ライブ表示、文章整形、言語、確定モデルを設定します。画像は Qwen3-ASR を選んだ例です。

<img src="githubreadme/ui-home-2026-11-25.png" alt="右 Option ホットキー、既定マイク、ライブ表示、Text Processing、Qwen3-ASR の選択を表示する Home" width="480">

<details>
<summary>Hotwords・History・Other の画面</summary>

**Hotwords** — Qwen3-ASR 専用の語彙ヒントを追加します。Granite と Cohere には適用されません。

<img src="githubreadme/ui-hotwords-2026-11-25.png" alt="語彙ヒントの入力欄と Granite CTC は非対応という説明を表示する Hotwords" width="480">

**History** — 保存期間の指定、履歴検索、整形後テキストと原文のコピーができます。

<img src="githubreadme/ui-history-2026-11-25.png" alt="無期限保存、検索欄、LLM 整形結果、展開した元の ASR テキストを表示する History" width="480">

**Other** — 外観、Cohere の文字起こしスタイル、モデルの自動解放、ログイン時の起動を設定します。

<img src="githubreadme/ui-other-2026-12-17.png" alt="Other で Cohere Transcript Style は DEFAULT、Model Auto-Unload は 5 分、Launch at Login はオン" width="480">

</details>

<a id="testing"></a>

## テスト

通常のアドホック署名でアプリの単体テストを実行します。既定ではモデルやマイクは不要です。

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

一時フォルダーを使うのは、Documents 内のリポジトリから XCTest がネイティブ framework を読み込む際に発生した、macOS のファイルアクセス確認を避けるためです。共有スキームのテスト起動引数には `--ui-testing` を指定し、モデルのダウンロードやマイク機器に依存しない構成にしています。

アプリのテストでは設定の保存、Cohere のスタイルと言語指定、長い録音の分割、プロンプト生成、ライブ音声の順序、履歴の保存期間と復旧、GGUF キャッシュ検証、ローカルサーバーの認証と停止などを確認します。

- ローカルサーバーを模擬するテストには `/usr/bin/python3` が必要です。
- マイクの実機テストは `VIBINGSPEECH_TEST_MICROPHONE_UID` で入力デバイスを指定した場合に実行します。
- UI 自動テストには信頼済みの macOS 開発署名が必要です。上のコマンドは単体テストだけを実行します。

ネイティブのストリーミングパッケージには独立したテストもあります。

```sh
swift test --package-path Packages/TranscribeRuntime --disable-keychain
```

パッケージのテストには、モデル不要のライフサイクル確認と実モデルを使うストリーミング統合テストがあります。実モデルのテストは任意実行です。`VIBINGSPEECH_TEST_NEMOTRON_GGUF` に対応する Q8_0 ファイルを、`VIBINGSPEECH_TEST_NEMOTRON_PCM` にモノラル 16 kHz・リトルエンディアン float32 の PCM ファイルを指定します。未指定なら、モデル不要のテストだけを実行します。

<a id="release-archive-and-signing"></a>

## リリース用アーカイブと署名

ローカルで使用するリリース用アプリバンドルを作成します。

```sh
./script/archive.sh
```

既存の出力先 `build/VibingSpeech.xcarchive` と `build/VibingSpeech.app` は置き換えます。arm64 向けにビルドし、内部コードからアプリ本体の順に**アドホック署名**（`--sign -`）を行います。Hardened Runtime と Audio Input・Disable Library Validation の両 entitlement を維持し、署名・runtime フラグ・必須の両 entitlement・アプリ内の Version／Build と Xcode 設定の一致を検証します。

バージョンは `VibingSpeech.xcodeproj` の `MARKETING_VERSION` と `CURRENT_PROJECT_VERSION` で変更し、`Info.plist` の対応する変数参照は維持します。この手順で生成するのはアドホック署名済みのローカル用バンドルであり、Developer ID 署名・公証済みの配布物ではありません。

<a id="troubleshooting"></a>

## トラブルシューティング

| 症状 | 確認すること |
| --- | --- |
| ホットキーや貼り付けが動かない | アクセシビリティ権限を有効にし、Home の **Retry Hotkey Setup** を使用します。 |
| 選択したマイクが使えない | 再接続するか別の入力を選び、録音し直します。デバイス選択は録音開始時に適用します。 |
| Cohere を読み込めない | `llama --version` で 1.2.0 以降か確認します。初回は本体と音声エンコーダーの両方をダウンロードします。 |
| Text Processing が起動しない | 状態表示を確認し、`llama` が導入済みで Qwen3 Instruct 2507 に対応しているか確認します。古いものは自動更新せず、起動エラーを表示します。 |
| 推論用ポートがすべて使用中 | 候補ポートのいずれかを空けるか、別の VibingSpeech を終了して再試行します。 |
| アイドル中にモデルが解放される | **Other → Model Auto-Unload** の時間を変更するか、Off にします。 |
| ごく短い録音で文字が出ない | 16 kHz で 800 サンプル（50 ms）未満の音声は破棄します。 |
| transcribe.cpp 更新後に CTranscribe のモジュールエラーが出る | Xcode のビルド成果物をクリーンにするか、新しい Derived Data フォルダーで再ビルドします。 |
| XCTest がアプリ起動前に待機する | テスト手順にある一時フォルダーをビルド先に使用します。 |

<a id="project-structure"></a>

## プロジェクト構成

| パス | 役割 |
| --- | --- |
| `VibingSpeech.xcodeproj` | アプリ・単体テスト・UI テストの主要ターゲット |
| `VibingSpeech/App` | アプリのライフサイクルと録音処理の管理 |
| `VibingSpeech/Services` | マイク収録・ASR・llama サーバー・モデル取得・権限・貼り付け |
| `VibingSpeech/Persistence` | 設定・履歴ジャーナル・Hotwords |
| `VibingSpeech/Views` | SwiftUI 画面と録音オーバーレイ |
| `Packages/TranscribeRuntime` | transcribe.cpp のモデル管理・推論・キャンセル |
| `script` | ビルド・起動とリリース用アーカイブの入口 |

SwiftUI、AppKit、Core Audio、AVFoundation、Carbon、ServiceManagement を使用しています。

<a id="license"></a>

## ライセンス

VibingSpeech は [MIT ライセンス](LICENSE)です。ライブラリとモデルの重みにはそれぞれ別のライセンスが適用されます。[TranscribeThirdPartyNotices.txt](VibingSpeech/Resources/TranscribeThirdPartyNotices.txt) に同梱 transcribe.cpp のライセンス通知を収録しています。
