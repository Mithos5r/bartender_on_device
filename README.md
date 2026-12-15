# Bartender On Device

An on-device, AI-powered cocktail assistant built with Flutter. It runs Google's
**Gemma 4 (E2B)** model locally through [`flutter_edge_ai`](https://pub.dev/packages/flutter_edge_ai)
and the **LiteRT LM** engine — no cloud inference, no API keys, no conversation
data leaving the device.

Ask for a classic recipe, a modern twist, a mocktail, an ingredient substitution,
a bar technique or a food pairing, and get a streaming response from a virtual
bartender with 20+ years of (virtual) experience.

## Highlights

- **100% on-device inference** via `flutter_edge_ai` + `flutter_edge_ai_litertlm` (LiteRT LM).
- **First-run setup** that downloads the model (~2.59 GB) from Hugging Face, with
  progress reporting, retry and a 120 s stall watchdog.
- **Streaming chat UI** with token-by-token rendering and Markdown output.
- **Local chat history** persisted with `shared_preferences` and restored on launch.
- **Scoped persona**: a system prompt keeps the assistant inside cocktails,
  techniques, ingredients and pairings.

## Architecture

```
lib/main.dart
└── app/                     BartenderApp, theme, bootstrap
    └── features/chat/
        ├── ui/              screens and widgets (never touches the engine)
        └── models/          ChatController (ChangeNotifier) → ChatMessage
            └── core/
                ├── model/   ModelConfig, ModelService (engine lifecycle)
                ├── persona/ cocktailSystemPrompt
                └── storage/ ChatStorage (shared_preferences)
```

Rules enforced by the layout: UI never talks to the inference engine directly;
`core/` does not import UI; state is plain `ChangeNotifier`.

## Requirements

- **Flutter** stable with **Dart `^3.13.0`** (tested with Flutter 3.50).
- Platform toolchains:
  - **iOS** — Xcode, deployment target `16.0`. Plugins use **Swift Package Manager**; no CocoaPods step.
  - **Android** — Android SDK/NDK, `minSdk 30`, `arm64-v8a` only.
  - **macOS** — Xcode, deployment target `14.0` (still uses CocoaPods for the host app).
  - **Linux / Windows** — the usual Flutter desktop toolchains.
- ~2.6 GB of free space for the model file.

## Getting started

```bash
git clone https://github.com/Mithos5r/bartender_on_device.git
cd bartender_on_device
flutter pub get
flutter run            # pick a device, or: flutter run -d macos
```

```bash
flutter analyze        # static analysis
flutter test           # unit tests
```

### Regenerating untracked files

Lockfiles and generated plugin registrants are **not versioned** (see
`.gitignore`). They are recreated by the toolchain:

```bash
flutter pub get                              # pubspec.lock + plugin registrants
cd macos && pod install && cd ..             # macos/Podfile.lock
```

## Configuring the model

The model is described by a sealed `ModelConfig` in
[`lib/core/model/model_config.dart`](lib/core/model/model_config.dart). The default
is `GemmaModel`:

| Setting | Default |
| --- | --- |
| File | `gemma-4-E2B-it.litertlm` (~2.59 GB) |
| Source | `https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm` |
| Context | 2048 tokens |
| Max output | 512 tokens |
| Sampling | `topK: 1` (greedy) |
| Backend | GPU preferred, automatic CPU fallback |

On first launch the app offers to download the file. If the Hugging Face repo is
gated, paste an access token in the setup screen — it is used for that download
only and **never stored**.

To use another LiteRT LM model, add a `ModelConfig` subclass (file name, URL,
`ModelType`, `ModelFileType`, context/output limits) and point
`kDefaultModel` at it.

## Privacy

- Inference happens **only on the device**. There is no analytics, telemetry or
  backend.
- The only network request is the one-time model download from Hugging Face.
- Chat history lives in `shared_preferences` under the `chat_history_v1` key and
  never leaves the device. Uninstalling the app (or clearing app data) removes it.
- No API keys, credentials or user identifiers are collected.

## Platform notes

- **Web**: the engine boots, but the native `.litertlm` model does not run in a
  browser; generation needs a dedicated `-web.litertlm` export.
- **GPU** is a preference with silent fallback to CPU (expected on simulators).
- **iOS accents bug**: duplicated accents with a hardware keyboard is an upstream
  Flutter issue ([flutter/flutter#146486](https://github.com/flutter/flutter/issues/146486)).

## Documentation

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — layers, startup and chat flows, state machines.
- [`docs/CODE_WALKTHROUGH.md`](docs/CODE_WALKTHROUGH.md) — file-by-file walkthrough and design rationale.
- [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) — known issues and fixes.
- [`docs/PROJECT_STATUS.md`](docs/PROJECT_STATUS.md) — development status snapshot.

The docs are written in Spanish.

## Security

Please do not open a public issue for security problems. See
[`SECURITY.md`](SECURITY.md) for the private reporting channel.

## License

[MIT](LICENSE) © 2026 Mithos5r
