# Troubleshooting — Bartender On Device

Problemas conocidos, su causa y cómo resolverlos.

---

## 1. Tildes duplicadas / descolocadas al escribir (iOS con teclado físico)

**Síntoma**: al escribir con acentos sale algo como `m´ás` en vez de `más`. Lo mismo con diéresis (`ü`) y otras teclas muertas.

**Causa**: es un **bug del engine de Flutter en iOS**, no de esta app. El plugin de entrada de texto (`FlutterTextInputPlugin`) no reemplaza correctamente el rango "composing"/"marked" al insertar una tecla muerta con teclado hardware, así que el acento se duplica.

- Issue: [flutter/flutter#146486](https://github.com/flutter/flutter/issues/146486) (relacionado: [#59541](https://github.com/flutter/flutter/issues/59541))
- PR de arreglo (pendiente de aterrizar): [#191062](https://github.com/flutter/flutter/pull/191062) — _"\[iOS\] TextField should support typing accented words with external keyboard"_

Se reproduce en **cualquier** app Flutter con un `TextField` y teclado físico en iOS, no solo en esta.

**Workarounds mientras tanto:**
- **Simulador**: menú `I/O → Keyboard` y **desmarca** "Connect Hardware Keyboard". Usa el teclado en pantalla (táctil), que compone bien las tildes.
- **Dispositivo real**: evita teclado externo para texto con tildes; usa el teclado en pantalla.
- **Acción definitiva**: `flutter upgrade` cuando el PR se publique y verificar de nuevo.

**Decisión del proyecto**: no se aplica parche a nivel de app (un `TextInputFormatter` heurístico sería frágil y podría romper usos legítimos de `´`); se espera el fix upstream. Ver README → _Known limitations_.

---

## 2. La generación es lenta / se detecta backend CPU

**Síntoma**: la carga tarda 20–40 s y los logs muestran `bundle sampler: none` y/o que se usa CPU.

**Causa**: `PreferredBackend.gpu` es una **preferencia**, no una garantía. Si el dispositivo o el simulador no ofrecen aceleración compatible, el engine cae a CPU automáticamente.

**Qué hacer:**
- En simulador iOS, CPU es esperado.
- En dispositivo real, verifica que el modelo soporte el backend de GPU del equipo.
- La generación seguirá funcionando en CPU, solo más despacio.

---

## 3. Error de autorización al descargar el modelo

**Síntoma**: fallo de descarga con error de autorización/acceso.

**Causa**: algunos modelos de Hugging Face son **gated** (restringidos).

**Solución**: en la pantalla de setup, toca el icono de **llave** y pega un **token de acceso de Hugging Face**. Se usa solo para esa descarga.

---

## 4. "No se pudo cargar el modelo" tras la descarga

**Causas posibles**: descarga incompleta/corrupta o interrupción durante la carga.

**Solución**: usa el botón **Reintentar descarga** en la pantalla de setup (el estado pasa a `error` → reintenta). Si persiste, haz un clean install (sección 5).

---

## 5. Reset / clean install (desarrollo en macOS)

Si el sandbox de macOS o los datos derivados quedan en mal estado:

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

Esto borra el contenedor de la app (incluido el modelo descargado), los datos derivados de Xcode y los artefactos de build.

---

## 6. Web: el modelo no genera

**Síntoma**: en web el engine se inicializa pero no produce texto.

**Causa**: el archivo nativo `gemma-4-E2B-it.litertlm` **no se ejecuta en el navegador**. Web requiere un export dedicado `-web.litertlm` del modelo.

**Estado**: el setup web (módulos `cache_api.js`, `opfs_helper.js`, `@litert-lm/core` **0.20.0** en `web/index.html`, con `window.litertLm = m;`) está cableado, pero la generación web necesita ese export web del modelo. Ver README → _Web note_.

---

## 7. Errores de build / versiones de SDK

- **Dart/Flutter**: `flutter_edge_ai ^2.8.0` y `flutter_edge_ai_litertlm ^1.22.1` requieren Dart `>=3.12.0` y Flutter `>=3.44.0`; `material_ui ^1.12.0` requiere Dart `>=3.13.0` y Flutter `>=3.47.0`. Si `flutter pub get` falla, ejecuta `flutter --version` y actualiza con `flutter upgrade`.
- **Android**: `minSdk = 30`, solo `arm64-v8a`.
- **iOS**: deployment target `16.0`. Los plugins se integran con **Swift Package Manager**; no hay `Podfile` ni hace falta `pod install`.
- **macOS**: deployment target `14.0` (lo exige `flutter_edge_ai_litertlm` 1.22); ya no necesita la fase de staging de LiteRT-LM. `Release.entitlements` sigue necesitando `com.apple.security.cs.disable-library-validation`.

Diagnóstico general:

```bash
flutter doctor -v
flutter clean && flutter pub get
```

---

## 8. La descarga se queda atascada en "Waiting for download completion..."

**Síntoma**: la primera descarga del modelo (≈ 2.59 GB) se queda en `🔵 Waiting for download completion...` y no avanza, aunque la app siga abierta. Es más probable tras borrar y reinstalar la app en el simulador.

**Causa**: iOS está intentando descargar de Hugging Face por **HTTP/3 (QUIC)** y la conexión se queda sin datos (`NSURLErrorDomain -1001`, `HTTP load failed, 0/0 bytes`). `URLSession` reintenta internamente y no entrega el fallo a Dart; además, `background_downloader` tiene un `resourceTimeout` de 4 h por defecto, así que la UI puede esperar indefinidamente. Es frecuente con **VPN**, MTU poco habituales o redes que no dejan pasar QUIC. Por HTTP/2 la misma URL funciona.

**Workaround inmediato**:

1. Cierra la app.
2. Desactiva la VPN o cambia de red (hotspot del móvil, otra Wi-Fi).
3. Reinicia el simulador:
   ```bash
   xcrun simctl shutdown <DEVICE_ID>
   xcrun simctl boot <DEVICE_ID>
   ```
4. Vuelve a ejecutar la app y pulsa **Reintentar descarga**.

Si el simulador sigue con estado raro, `xcrun simctl erase <DEVICE_ID>` lo limpia por completo (borra todos los datos del simulador).

**Comportamiento actual de la app**: `ModelService.downloadModel()` arma un watchdog de **120 s** que se reinicia con cada evento de progreso. Si no hay progreso en ese tiempo, cancela la descarga con `CancelToken` y lanza `ModelDownloadStalledException`; la pantalla de setup muestra el error y el botón **Reintentar descarga**. Esto no evita el problema de red, pero evita el cuelgue infinito.

---

## 9. Tras borrar y reinstalar la app: "already in progress" / TaskStatus.canceled

**Síntoma**: en el log aparece:

```text
Task ... already in progress, attaching to existing...
TaskStatusUpdate (existing): TaskStatus.canceled
```

y después se reintenta la descarga.

**Causa**: al borrar la app, iOS elimina el contenedor de datos pero puede conservar durante un tiempo la sesión background de `nsurlsessiond` asociada al bundle ID. Al volver a instalar, `flutter_edge_ai`/`background_downloader` se enganchan a esa tarea antigua, la ven cancelada y reencolan una nueva. Es un comportamiento esperado del reintento, no un fallo de la app.

**Qué hacer**: normalmente no hay que hacer nada; el reintento continúa solo. Si la descarga no arranca, aplica el workaround de la sección 8 (red/VPN + reinicio del simulador) o borra el simulador con `xcrun simctl erase <DEVICE_ID>`.

---

## 10. Warning de CocoaPods aunque todos los plugins son Swift Packages

**Síntoma**: al ejecutar en iOS aparece:

> All plugins found for ios are Swift Packages, but your project still has CocoaPods integration...

**Causa**: el proyecto ya usa la integración SPM de Flutter (`FlutterGeneratedPluginSwiftPackage`), pero quedaban restos de CocoaPods (`ios/Podfile`, `ios/Podfile.lock`, `ios/Pods/` e includes a `Pods-Runner.*.xcconfig` en `ios/Flutter/Debug.xcconfig` y `Release.xcconfig`). El warning es benigno: no rompe el build, pero añade tiempo y ruido.

**Solución aplicada**:

```bash
cd ios
pod deintegrate
rm -rf Pods Podfile Podfile.lock
```

Después se quitaron los `#include?` de Pods de `Debug.xcconfig` y `Release.xcconfig`, y se eliminó la referencia `Pods/Pods.xcodeproj` de `Runner.xcworkspace/contents.xcworkspacedata`. Para verificar:

```bash
cd ..
flutter clean
flutter pub get
flutter run
```

El warning debe desaparecer. Si vuelve a aparecer, revisa que no se haya regenerado un `ios/Podfile`.
