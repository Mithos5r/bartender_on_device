# Bartender On Device

An on-device, AI-powered cocktail assistant built with Flutter. The app runs Google's **Gemma 4 (E2B)** model locally on the user's device via `flutter_edge_ai` + LiteRT LM — no cloud, no API keys, no data leaves the phone. Ask for classic recipes, modern twists, mocktails, ingredient substitutions, bar techniques, or food pairings, and get a streaming response from a virtual bartender with 20+ years of virtual experience.

> Project folder: `bartender_on_device`
> Internal app name (bundle id / package): `dev.mithos5r.bartender`

---

# Estado del proyecto (dashboard de contexto — no re-leer los docs)

**Qué es:** un asistente de cócteles con IA que corre **100 % en el dispositivo**. La primera vez descarga el modelo Gemma 4 E2B (≈ 2.59 GB, formato `.litertlm`) desde Hugging Face; a partir de ahí toda la inferencia es local con LiteRT LM — sin nube, sin API keys, sin datos que salgan del teléfono. Flujo principal: texto libre del usuario → streaming token a token → respuesta de un bartender virtual (20+ años de experiencia) renderizada como Markdown. Público objetivo: aficionados a la coctelería (recetas, sustituciones, técnicas, mocktails, maridajes), en español.

## Estado por fases (verificado contra git log y docs — última comprobación: 2026-10-22, commit `e706b30`, rama `main` limpia)

- ✅ **Completa y verificada** — Scaffold del proyecto (2026-10-20) y PRs #1/#2/#3 fusionados (2026-10-22): capa core (modelo, config, persona, storage) + UI de chat completa.
- ✅ **Completa y verificada** — Tests de round-trip de serialización (`test/widget_test.dart`) y `flutter analyze` limpio, según `docs/CODE_WALKTHROUGH.md` §14.
- 🧪 **Pendiente de prueba en dispositivo real** — los docs solo constatan comportamiento en simulador iOS / macOS dev: falta validar GPU real y latencia en Android/iOS físico (`minSdk 30`, `arm64-v8a`, iOS target 16.0).
- 🧪 **Pendiente de prueba** — navegación web: el setup está cableado pero requiere export `-web.litertlm` del modelo (ver Deuda).
- 🚧 **En curso** — nada activo documentado.

## Paquetes realmente usados por feature (versiones de `pubspec.lock`, fuente de `pubspec.yaml`)

| Feature / área | Paquete (versión resuelta) |
| --- | --- |
| Boot e inicialización del engine de IA | `flutter_edge_ai` **2.8.0** |
| Runtime de inferencia local (LiteRT LM) | `flutter_edge_ai_litertlm` **1.22.1** |
| Persistencia del historial de chat | `shared_preferences` **2.5.6** |
| Rutas de archivo del modelo (plataforma) | `path_provider` **2.1.6** |
| Render Markdown de las respuestas | `flutter_markdown_plus` **1.0.12** |
| Apertura de enlaces en respuestas | `url_launcher` **6.3.3** |
| UI Material | `material_ui` **1.12.0** |
| Lints (dev) | `flutter_lints` **6.0.0** |

Requisitos: Dart SDK `^3.13.0` en `pubspec.yaml`; `pubspec.lock` exige Dart `>=3.13.0` y Flutter `>=3.47.0`.

## Infraestructuras clave

- **Modelo:** `gemma-4-E2B-it.litertlm` (Gemma 4 E2B instruction-tuned, `ModelType.gemma4`) desde `https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/`. Contexto 2048 tokens, max output 512, `topK: 1` (greedy), backend preferido GPU con fallback automático a CPU. Peso: ≈ 2.59 GB en disco.
- **Hugging Face:** fuente de descarga; modelos gated requieren token de acceso (usado solo para esa descarga).
- **Storage local:** una cadena JSON bajo la clave `chat_history_v1` en `shared_preferences` (solo mensajes terminados, no-streaming).
- **Web:** engine LiteRT-LM inicializa igual (módulos `cache_api.js`, `opfs_helper.js`, `@litert-lm/core` **0.20.0** en `web/index.html`, `WebStorageMode.streaming`), pero no genera sin export web del modelo.

## Arquitectura (recorrido del código + reglas de trabajo)

```
main.dart  →  app/ (app.dart + _Bootstrap, theme.dart)
           →  features/chat/ui      (pantallas y widgets)
           →  features/chat/models  (chat_controller.dart, chat_message.dart)
           →  core/model + core/persona + core/storage
```

Reglas vigentes (de `docs/ARCHITECTURE.md`): la UI **nunca** habla con el motor de IA directamente (pasa por `ChatController` → `ModelService`); `core/` no importa UI; ningún widget importa `flutter_edge_ai` salvo `setup_screen.dart` (solo por `DownloadException`); estado en `ChangeNotifier`, no Riverpod/Bloc.

## Flujo end-to-end

1. `_Bootstrap` comprueba si el modelo está en disco → `ChatScreen` o `SetupScreen` (el disco es la fuente de verdad; no hay flag de "ya configurado").
2. **Setup:** descarga con barra de progreso (0–100) y token opcional → carga del modelo (20–40 s) → `createChat(systemInstruction: cocktailSystemPrompt)`.
3. **Chat:** usuario envía texto → burbuja de asistente vacía se rellena con cada token del `Stream<String>` (`generateChatResponseAsync`, filtrando `TextResponse`) → `notifyListeners()` por token → autoscroll en `addPostFrameCallback` → al terminar, persistencia del historial.
4. Botón enviar/detener en el mismo `IconButton` según `isGenerating`; cancel → `stopGeneration()`.

## Mapa de docs

| Consultar | Para |
| --- | --- |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Flujos (arranque, streaming), máquinas de estado (`ChatPhase`, `SetupStatus`), ciclo de vida del modelo, decisiones de diseño |
| [docs/CODE_WALKTHROUGH.md](docs/CODE_WALKTHROUGH.md) | Explicación archivo por archivo, glosario de la API `flutter_edge_ai`, tests |
| [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | Bugs conocidos + root-causes, workarounds (tildes iOS, descarga HTTP/3/VPN, reinstalación), migración CocoaPods→SPM, reset/clean-install macOS, requisitos de SDK por plataforma |

## Deuda / pendientes de verificación

- **Bug upstream (reportado, no de la app):** tildes duplicadas con teclado físico en iOS — `flutter/flutter#146486`; fix pendiente en PR `#191062`. Decisión del proyecto: no parchear con `TextInputFormatter` heurístico (frágil); esperar al fix y hacer `flutter upgrade`.
- **Generación en web:** requiere export dedicado `-web.litertlm` del modelo; el setup web está cableado pero sin generación funcional.
- **GPU no garantizada:** `PreferredBackend.gpu` es preferencia con fallback silencioso a CPU (en simulador iOS es lo esperado; verificar en dispositivo real).
- **Migración potencial a SQLite (`sqflite`):** `shared_preferences` solo aguanta un historial corto; si crece, sería el primer candidato a migrar (decisión documentada en `docs/ARCHITECTURE.md` §7).
- **Entitlement macOS:** `Release.entitlements` requiere `com.apple.security.cs.disable-library-validation` (LiteRT-LM), documentado en `docs/TROUBLESHOOTING.md` §7.

## Features en detalle

### 1. Chat en streaming 100 % off-device
- **Qué hace:** pídeme un clásico, un twist moderno, un mocktail o una sustitución y recibo una receta que se va escribiendo en vivo, token a token, con formato Markdown, autoscroll y botón de detener. Un "bartender virtual" en el bolsillo, sin conexión.
- **Cómo lo hace:** `flutter_edge_ai` 2.8.0 registra el engine `flutter_edge_ai_litertlm` 1.22.1 (LiteRT LM) en `main.dart`; `ModelService` (singleton) emite un `Stream<String>` con `async*` filtrando `TextResponse.token`; `ChatController` (ChangeNotifier) muta el texto de la burbuja y repinta en cada token.
- **Lo interesante:** la burbuja de asistente se crea **vacía y mutable** — la misma instancia de `ChatMessage` crece con el stream; si el stream falla tras recibir tokens, se conserva lo recibido y solo se marca `error` (no se descarta la respuesta parcial).

### 2. Setup / downloader del modelo (primera ejecución)
- **Qué hace:** la primera vez, la app te ofrece descargar el modelo Gemma 4 (≈ 2.59 GB) con barra de progreso, soporte para token de Hugging Face si el repo es gated, y reintentos automáticos.
- **Cómo lo hace:** builder fluido `FlutterEdgeAi.installModel(...).fromNetwork(config.url, token: ...).withCancelToken(...).withProgress(...).install()` con `maxDownloadRetries: 5`; `_Bootstrap` decide Setup vs. Chat según el archivo en disco; máquina de estados `SetupStatus` (downloading → loading → ready). Un watchdog de 120 s sin progreso cancela la descarga y muestra el error con botón de reintento, en vez de dejar la UI colgada.
- **Lo interesante:** la carga en memoria tarda 20–40 s → `_LoadingBlock` con `Stopwatch`+`Timer` muestra "Llevas Xs cargando" para dar feedback (doc-expanded en `CODE_WALKTHROUGH.md` §12); en carga fallida el botón "Reintentar" reusa los estados de error sin reiniciar la app.

### 3. Historial de chat persistente
- **Qué hace:** al reabrir la app, tu conversación sigue ahí, lista para continuar.
- **Cómo lo hace:** `ChatStorage` (singleton) serializa `List<ChatMessage>` a una única cadena JSON bajo `chat_history_v1` en `shared_preferences` 2.5.6; recarga en `initialize()` del controlador.
- **Lo interesante:** solo persisten los mensajes no-streaming (estados intermedios fuera); la deserialización usa `orElse` defensivo para que un JSON corrupto degrade a valores por defecto en lugar de crashear; clave versionada (`_v1`) pensada para migraciones futuras. Test de round-trip cubre esto (`test/widget_test.dart`).

### 4. Persona + scope estricto de coctelería (vía system prompt)
- **Qué hace:** el asistente solo habla del bar — cócteles, técnicas, ingredientes, historia, maridajes — y redirige con una frase amable cualquier otro tema. Sin consejos médicos, sin inventar marcas, respuestas de 80–200 palabras.
- **Cómo lo hace:** no hay código Dart de alcance; es 100 % el `systemInstruction` de `core/persona/cocktail_system_prompt.dart`, inyectado en `createChat(systemInstruction: ...)` tanto en setup como al recrear chat tras "Borrar conversación".
- **Lo interesante:** decisión documentada de separar "lo que es del modelo" (config en `ModelConfig` sellada) de "lo que es de la app" (persona en `core/persona/`): `ModelService` queda agnóstico del dominio. `topK: 1` (greedy) se eligió por determinismo en recetas, no por calidad creativa.

### 5. Render Markdown con enlaces
- **Qué hace:** las recetas salen con listas, negritas y enlaces clicables (a fuentes/recursos), legibles en pantalla móvil.
- **Cómo lo hace:** `flutter_markdown_plus` — `MarkdownBody` con `MarkdownStyleSheet` a medida según el rol del mensaje; `onTapLink` → `url_launcher` (`launchUrl`), solo desde la paleta de los docs.
- **Lo interesante:** el theme (Material 3 `ColorScheme.fromSeed`, seed cobre `#B87333`, tonos madera/cuero `#14110F`/`#1B1714`) fuerza modo oscuro pese a definir ambos temas — decisión de ambiente "bar".

---

## Highlights

- **100% on-device inference** powered by `flutter_edge_ai` and the LiteRT LM engine (`flutter_edge_ai_litertlm`).
- **First-run setup flow** that downloads the Gemma 4 E2B model (≈ 2.59 GB) directly from Hugging Face, with progress reporting and optional token support.
- **Chat interface** with streaming responses, token-by-token typing indicator, and an empty state for new conversations.
- **Persistent chat history** stored locally with `shared_preferences` (reloaded on launch).
- **Light/dark themed** Material 3 UI (`AppTheme.dark()`), mobile-first, readable on small screens.
- **Strict domain scoping** — the assistant stays in the bar: cocktails, mixology, ingredients, bar techniques, history, and food pairings. Off-topic questions are politely redirected.

---

## Documentation

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — how the app works: layers, startup and chat data flows, state machines (`ChatPhase`, `SetupStatus`), model lifecycle. (Spanish)
- [`docs/CODE_WALKTHROUGH.md`](docs/CODE_WALKTHROUGH.md) — file-by-file explanation of the code with the reasoning behind each decision. (Spanish)
- [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) — known issues and fixes: iOS accent bug, CPU fallback, gated model, stalled downloads (HTTP/3/VPN), reinstall/background task, CocoaPods→SPM migration, web limitation, clean install. (Spanish)

---

## Tech Stack

| Layer | Technology |
| --- | --- |
| UI | Flutter + [`material_ui`](https://pub.dev/packages/material_ui) `^1.12.0` (Material 3) |
| Language | Dart `^3.13.0` |
| Local LLM runtime | [`flutter_edge_ai`](https://pub.dev/packages/flutter_edge_ai) `^2.8.0` |
| Inference engine | [`flutter_edge_ai_litertlm`](https://pub.dev/packages/flutter_edge_ai_litertlm) `^1.22.1` (LiteRT LM) |
| Model | `gemma-4-E2B-it.litertlm` (Gemma 4 E2B, instruction-tuned) |
| Local storage | [`shared_preferences`](https://pub.dev/packages/shared_preferences) `^2.5.6` |
| File paths | [`path_provider`](https://pub.dev/packages/path_provider) `^2.1.6` |
| Markdown rendering | [`flutter_markdown_plus`](https://pub.dev/packages/flutter_markdown_plus) `^1.0.12` |
| External links | [`url_launcher`](https://pub.dev/packages/url_launcher) `^6.3.3` |
| Lints | [`flutter_lints`](https://pub.dev/packages/flutter_lints) `^6.0.0` |

---

## Project Structure

```
lib/
├── main.dart                       # App entry — initializes FlutterEdgeAi + LiteRtLmEngine
├── app/
│   ├── app.dart                    # MaterialApp + bootstrap (decides setup vs. chat)
│   └── theme.dart                  # Dark Material 3 theme
├── core/
│   ├── model/
│   │   ├── model_service.dart      # Singleton: model load, chat lifecycle, streaming
│   │   └── model_config.dart       # Sealed ModelConfig + GemmaModel (URL, type, limits)
│   ├── persona/
│   │   └── cocktail_system_prompt.dart  # Bartender persona + response format
│   └── storage/
│       └── chat_storage.dart       # Persists chat history in shared_preferences
└── features/
    └── chat/
        ├── models/
        │   ├── chat_controller.dart # State controller (initialize, send, cancel, reset)
        │   └── chat_message.dart    # Message model
        └── ui/
            ├── chat_screen.dart     # Main chat screen
            ├── setup_screen.dart    # First-run model download screen
            └── widgets/
                ├── message_bubble.dart
                ├── model_status_card.dart
                ├── typing_indicator.dart
                ├── input_bar.dart
                └── empty_state.dart
```

---

## Getting Started

### Prerequisites

- **Flutter SDK** with Dart `^3.13.0` (the packages `flutter_edge_ai ^2.8.0` and `flutter_edge_ai_litertlm ^1.22.1` require Flutter `>=3.44.0`; `material_ui ^1.12.0` requires Dart `>=3.13.0` and Flutter `>=3.47.0`)
- A target platform toolchain installed and configured:
  - **iOS** — Xcode (deployment target `15.0`+, this project uses `16.0`). Plugin integration uses **Swift Package Manager**; no CocoaPods/`pod install` needed.
  - **Android** — Android Studio + Android SDK / NDK (**`minSdk 30`**, `arm64-v8a` only)
  - **macOS** — Xcode command-line tools + CocoaPods, deployment target `14.0`+ (no extra LiteRT-LM build phase is needed since `flutter_edge_ai_litertlm` 1.22)
  - **Windows / Linux / Web** — standard Flutter desktop / web toolchains

Verify your setup:

```bash
flutter doctor
```

### Install dependencies

```bash
flutter pub get
```

### Run

```bash
# Default device
flutter run

# Pick a specific target
flutter run -d macos
flutter run -d ios
flutter run -d android
flutter run -d chrome
```

On first launch the **Setup Screen** will appear. Tap **Download** to fetch the Gemma 4 E2B model from Hugging Face (≈ 2.59 GB). Once the model is on disk, the app boots directly into the chat screen on subsequent runs.

> Some Hugging Face models are gated. If you receive an authorization error, paste a Hugging Face access token in the setup screen; it will be used only for that download.

> **Web note:** the web build initializes the LiteRT-LM engine (`cache_api.js`, `opfs_helper.js` and the `@litert-lm/core` **0.20.0** module are loaded in `web/index.html`), but the native `gemma-4-E2B-it.litertlm` file only runs on native platforms. On web, generation requires a dedicated `-web.litertlm` web export of the model.

---

## How It Works

1. **`main.dart`** calls `FlutterEdgeAi.initialize(...)` with the LiteRT LM inference engine before `runApp`.
2. **`app.dart` → `_Bootstrap`** checks whether the model is already installed on the device:
   - Yes → `ChatScreen`
   - No  → `SetupScreen`
3. **`SetupScreen`** downloads the model file, reports progress, then transitions to the chat. A 120 s no-progress watchdog cancels a stalled download and surfaces a retry instead of waiting forever.
4. **`ModelService`** is a singleton that owns the `InferenceModel` and `InferenceChat` instances, exposes streaming responses, and handles cancel / reset / dispose. It is model-agnostic: the concrete model comes from an injectable `ModelConfig` (defaults to `GemmaModel`).
5. **`ChatController`** drives the UI state: it feeds the system prompt, forwards user messages, listens to token streams, and persists the conversation through `ChatStorage`.
6. **`cocktail_system_prompt.dart`** defines the bartender persona, the recipe response format, and strict scope rules so the model stays on-topic.

---

## Configuring the Model

All model-related values live in [`lib/core/model/model_config.dart`](lib/core/model/model_config.dart), in the `GemmaModel` implementation of the sealed `ModelConfig`:

| `ModelConfig` getter | `GemmaModel` value |
| --- | --- |
| `url` | `https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm` |
| `fileName` | `gemma-4-E2B-it.litertlm` |
| `modelType` | `ModelType.gemma4` |
| `contextTokens` | `2048` |
| `maxOutputTokens` | `512` |
| `topK` | `1` (greedy) |
| `sizeBytes` | `2.59 GB` |

To target a different model, add another `final class` extending `ModelConfig` and assign it to `ModelService.instance.config` (the default is `kDefaultModel = GemmaModel()`).

---

## Available Scripts

```bash
flutter pub get        # Install / update dependencies
flutter run            # Run on a connected device / simulator
flutter build apk      # Build an Android APK
flutter build ios      # Build an iOS app
flutter build macos    # Build the macOS app
flutter test           # Run unit & widget tests
flutter analyze        # Static analysis (uses flutter_lints)
flutter clean          # Remove build artifacts
```

---

## Reset & Clean Install (macOS dev)

If the macOS sandbox or derived data gets into a bad state during development, the original developer used this recipe:

```bash
pkill -f "flutter.*run.*macos" || true
pkill -f "bartender_on_device" || true
DATA="$HOME/Library/Containers/dev.mithos5r.bartender"
[ -d "$DATA" ] && /System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister -u "$DATA" || true
rm -rf "$DATA"
rm -rf ~/Library/Developer/Xcode/DerivedData/Runner-*
cd "$HOME/Desktop/OwnerProjects/bartender_on_device"
flutter clean
rm -rf build/
```

---

## Scope & Safety Notes

- The assistant is **strictly** scoped to cocktails, mixology, bar service, alcoholic and non-alcoholic ingredients for mixed drinks, preparation techniques, cocktail history, food pairings, and bar culture. It will not answer unrelated questions (programming, medicine, news, general tech support, etc.) and will redirect you back to the bar.
- It will **not** give medical advice. For people in recovery it recommends seeking professional help.
- It will **not** invent specific commercial brands and will be transparent when it is uncertain about a recipe.
- For legal questions about serving alcohol, it recommends checking local regulations.
- Responses are tuned to be concise (≈ 80–200 words) and mobile-friendly.

---

## Known Limitations

- **Accented characters on iOS (physical/hardware keyboard):** typing accented letters can produce duplicated/garbled results (e.g. `más` → `m´ás`). This is an **upstream Flutter engine bug** ([flutter/flutter#146486](https://github.com/flutter/flutter/issues/146486)), not specific to this app, and reproduces in any Flutter app on iOS with an external keyboard. Workaround: on the Simulator disable **I/O → Keyboard → Connect Hardware Keyboard**, or use the on-screen keyboard. A fix is pending in [PR #191062](https://github.com/flutter/flutter/pull/191062); update Flutter (`flutter upgrade`) once it lands. See [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md).
- **Web generation requires a web model export:** the native `gemma-4-E2B-it.litertlm` file runs only on native platforms. Web needs a dedicated `-web.litertlm` export of the model.
- **First-run download can stall on HTTP/3/QUIC (especially with a VPN):** iOS may retry a dead connection internally for a long time without surfacing an error. The app now cancels after 120 s without progress and offers **Reintentar descarga**, but the underlying fix is to disable the VPN or switch networks. See [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md).

---

## License

This project is private / unpublished (`publish_to: "none"` in `pubspec.yaml`). Add a license of your choice before distributing.
