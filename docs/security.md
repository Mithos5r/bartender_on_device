# Seguridad — Bartender On Device

Documento interno (español) con las decisiones de seguridad y privacidad del
repositorio público. Para reportar una vulnerabilidad, ver
[`../SECURITY.md`](../SECURITY.md).

---

## 1. Modelo de amenaza (resumen)

La app no tiene backend ni cuentas de usuario. Todo el estado vive en el
dispositivo y la única llamada de red es la descarga inicial del modelo desde
Hugging Face. Por tanto, la superficie real es:

1. **Repositorio público**: fugas de secretos o datos personales en el árbol o el
   historial.
2. **Cadena de suministro**: paquetes de pub.dev y acciones de GitHub.
3. **Almacenamiento local**: historial de chat en `shared_preferences`.
4. **Red**: descarga del modelo por HTTPS (token opcional de Hugging Face).

Lo que **no** aplica: autenticación de usuarios, autorización por roles, base de
datos remota, cabeceras CORS/CSP de servidor, WAF o rotación de credenciales de
servicio.

---

## 2. Datos que maneja la app

| Dato | Dónde | Sale del dispositivo |
| --- | --- | --- |
| Historial de chat | `shared_preferences`, clave `chat_history_v1` | No |
| Modelo `.litertlm` | Almacenamiento de la app (~2.59 GB) | No (solo se descarga) |
| Token de Hugging Face (opcional) | Solo memoria, en el formulario de setup | Solo en la petición de descarga; nunca se persiste |

No hay telemetría, analítica, crash reporting ni identificadores de dispositivo.

---

## 3. Endurecimiento de plataforma

### Android

| Ajuste | Valor | Motivo |
| --- | --- | --- |
| `android:allowBackup` | `false` | El historial no debe salir en backups de nube. |
| `android:fullBackupContent` | `false` | Refuerzo para API ≤ 30. |
| `android:dataExtractionRules` | `res/xml/data_extraction_rules.xml` | Bloquea también la transferencia directa entre dispositivos (API 31+). |
| `android:networkSecurityConfig` | `res/xml/network_security_config.xml` | `cleartextTrafficPermitted="false"`. |
| `android:usesCleartextTraffic` | `false` | Sin HTTP en claro en ninguna ruta. |
| `android:exported` | Solo `MainActivity` (launcher) | Sin componentes exportados de más. |

Permisos declarados y justificación:

- `INTERNET`, `ACCESS_NETWORK_STATE`: descarga del modelo.
- `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC`, `WAKE_LOCK`,
  `POST_NOTIFICATIONS`: descarga larga en segundo plano con progreso.
- `uses-native-library` (`libOpenCL*`, `libvndksupport`): aceleración GPU del
  runtime LiteRT, opcionales (`required="false"`).

### macOS

| Fichero | Entitlements | Motivo |
| --- | --- | --- |
| `DebugProfile.entitlements` | `app-sandbox`, `allow-jit`, `network.server`, `network.client`, `disable-library-validation` | `network.server` es necesario para el debugger de Flutter; `allow-jit` para el VM de debug. |
| `Release.entitlements` | `app-sandbox`, `network.client`, `disable-library-validation` | Solo salida a red (descarga) y `dlopen` de las librerías de LiteRT. Se eliminaron `network.server`, `allow-jit` y el acceso a ficheros elegidos por el usuario, que no se usan. |

### iOS

- Sin excepciones ATS: todo el tráfico es HTTPS.
- `Runner.entitlements` mantiene `increased-memory-limit`,
  `increased-debugging-memory-limit` y `extended-virtual-addressing`, requeridos
  para cargar un LLM de ~2.6 GB en memoria.
- Integración de plugins por **Swift Package Manager** (sin `Podfile`).

### Linux / Windows

- Sin permisos adicionales; los manifiestos solo contienen metadatos de la app.

---

## 4. Secretos y credenciales

- `gitleaks detect --all --redact` sobre el historial: **0 hallazgos**.
- `gitleaks dir --redact` sobre el árbol de trabajo: **0 hallazgos**.
- No hay `.env`, keystores, certificados, service accounts ni `google-services.json`.
- **FASE de rotación de credenciales: N/A.** No existe ninguna credencial
  versionada que rotar. El token de Hugging Face lo introduce el usuario en
  runtime y no se guarda.

---

## 5. Datos personales e historial

El repositorio se publicó originalmente con metadatos personales en los commits
y en identificadores de plataforma. Se corrigió así:

- Identidad git local del repositorio fijada a la identidad pública
  `Mithos5r <46578341+Mithos5r@users.noreply.github.com>`.
- Historial reescrito con `git-filter-repo` (`--mailmap` + `--replace-text`) para
  normalizar autores/committers y sustituir el email personal, el nombre y el
  identificador de bundle antiguos.
- Bundle ID, `applicationId`, `namespace`, paquete Kotlin, `APPLICATION_ID` de
  Linux, `CompanyName` de Windows y textos de copyright unificados en
  `dev.mithos5r.bartender` / `Mithos5r`.
- El repositorio anterior se conserva **privado y archivado**; el público se creó
  de nuevo para que no queden refs de PR con los commits antiguos.

### Política de ficheros generados

No se versionan (ver `.gitignore`):

- `pubspec.lock`, `**/Podfile.lock`
- `**/generated_plugin_registrant.*`, `**/generated_plugins.cmake`,
  `macos/Flutter/GeneratedPluginRegistrant.swift`

Se regeneran con `flutter pub get` (y `pod install` en macOS). Se decidió
limpiarlos **solo en HEAD**, no en el historial: no son secretos y purgarlos
obligaría a otro force-push sin ganancia de seguridad.

---

## 6. Cadena de suministro y CI

- `.github/workflows/ci.yml`: `flutter pub get` + `flutter analyze` +
  `flutter test`, con `permissions: contents: read` y acciones **pinneadas por
  SHA**.
- `.github/dependabot.yml`: actualizaciones automáticas solo para
  `github-actions`. El ecosistema `pub` **no** se automatiza porque no se
  versiona `pubspec.lock` (evita PRs que reintroduzcan el lockfile).
- Secret scanning y push protection activos a nivel de repositorio.

---

## 7. Reglas de repositorio

Sobre `main` se aplica un ruleset que bloquea:

- borrado de la rama,
- `force-push` (`non_fast_forward`).

No se exige PR ni historia lineal, para no romper el flujo de trabajo del
propietario (commits directos a `main`).

---

## 8. Riesgos residuales y pendientes

| Riesgo | Estado |
| --- | --- |
| El repositorio archivado (privado) conserva el historial antiguo con datos personales. | Aceptado: ya no es público. Borrarlo es decisión del propietario. |
| Los builds nativos (iOS, Android, Windows, Linux) no se compilan en CI (solo Linux + analyze/test). | Pendiente: añadir runners de plataforma si se quiere cobertura total. |
| Entitlements de memoria de iOS con justificación documental, no verificable en CI. | Aceptado. |
| Token de Hugging Face en memoria durante la descarga. | Aceptado: no se persiste ni se loguea. |
| `disable-library-validation` en macOS Release. | Necesario para LiteRT; riesgo aceptado y documentado. |

---

## 9. Cómo verificar

```bash
# Clon limpio
git clone https://github.com/Mithos5r/bartender_on_device.git /tmp/bod-verify
cd /tmp/bod-verify

# Una sola rama y autores normalizados
git branch -a
git log --format='%an <%ae> | %cn <%ce>' | sort -u

# Sin secretos ni restos de identificadores antiguos
# (patrón regex, no literal, para que este documento no sea su propio falso positivo)
gitleaks detect --redact
git grep -inE 'es\.c[a-z]{6,}\.|/Users/|/home/[a-z]' || echo "sin restos"

# Lockfiles/generados no trackeados y regenerables
git ls-files | grep -E 'lock$|generated_plugin|GeneratedPluginRegistrant'
flutter pub get && flutter analyze && flutter test
git status --porcelain   # debe quedar vacío
```
