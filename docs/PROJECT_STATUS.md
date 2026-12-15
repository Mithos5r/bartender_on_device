# Estado del proyecto (dashboard de contexto — no re-leer los docs)

> Documento interno (español). Snapshot del estado de desarrollo.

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
