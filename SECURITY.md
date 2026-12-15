# Security Policy

## Reporting a vulnerability

**Please do not report security issues through public GitHub issues,
discussions or pull requests.**

Use GitHub's **Private Vulnerability Reporting**:

1. Open the **Security** tab of this repository.
2. Click **Report a vulnerability**.
3. Describe the issue, the affected platform/version, and the steps to reproduce.

Direct link: <https://github.com/Mithos5r/bartender_on_device/security/advisories/new>

Reports are handled privately. Please include a proof of concept and the impact
you believe the issue has; if you need to share logs, redact tokens, local paths
and personal data first.

## Scope

In scope:

- The Flutter/Dart code in `lib/` and the platform host projects
  (`android/`, `ios/`, `macos/`, `linux/`, `windows/`, `web/`).
- Data handling: what the app stores locally and when it uses the network.
- Secrets or personal data accidentally committed to this repository.

Out of scope:

- Vulnerabilities in third-party packages (`flutter_edge_ai`,
  `flutter_edge_ai_litertlm`, `shared_preferences`, …). Report those upstream;
  we will still bump the dependency where relevant.
- Vulnerabilities in the Gemma model weights or the LiteRT runtime itself.
- Issues that require a rooted/jailbroken device or physical access with
  unlocked bootloader.

## Supported versions

This is a personal project; only the latest commit on `main` is supported.

## What the app does with data

- No backend, no telemetry, no analytics.
- The only outbound request is the one-time model download from Hugging Face.
- An optional Hugging Face access token entered during setup is used for that
  download only and is never persisted.
- Chat history is stored locally (`shared_preferences`, key `chat_history_v1`).

## Disclosure

Once a fix is available we will publish a GitHub Security Advisory and credit the
reporter unless anonymity is requested.
