# Dayleaf

A private, Android-first care journal with personal routines, an inventory ledger, meal planning and a choice of optional AI connections. No account is needed for offline use.

[Build status](STATUS.md) · [Install and try it](docs/Friends.md) · [Operator guide](docs/Owner.md) · [Architecture and privacy](docs/Architecture.md) · [Testing and release](docs/Verification.md)

## Android 1.1 preview

[Private releases](https://github.com/Abhi190702/dayleaf/releases) are separate from the temporary Actions downloads. Only download an APK listed in a published release. The owner-signed channel is still pending. The isolated preview uses a disposable signing identity.

Use **Care → Plan seven days** for a dated review without an AI connection. In **Ask → AI connections** you can install [Qwen3 1.7B INT4](https://huggingface.co/litert-community/Qwen3-1.7B) for local conversations. This optional file is 977,184,032 bytes. Check [the verification record](docs/Qwen.md) for measured results, device gaps and safety limitations. Qwen can give confident wrong answers.

[Weekly overview](docs/screens/week-care.png) · [Week editor](docs/screens/week-editor.png) · [Plan differences](docs/screens/week-review.png)

## A day in the app

| Today | Care | Shelf |
| --- | --- | --- |
| ![Checklist](docs/screens/today.png) | ![Departments](docs/screens/care.png) | ![Shelf](docs/screens/shelf.png) |
| [Routine preview](docs/screens/plan.png) | [Product details](docs/screens/product.png) | [Dark mode](docs/screens/dark.png) |
| [Progress](docs/screens/progress.png) | [Ask in offline mode](docs/screens/ask.png) | [Welcome](docs/screens/welcome.png) |
| [Setup](docs/screens/setup.png) | [Skin questions](docs/screens/skin.png) | |

The images are Flutter test renders with an invented profile and an injected date. Live AI and account access have separate acceptance criteria.

## Build on Windows

Use Flutter 3.44.4 (Dart 3.12.2), Android Studio with JDK 21, Android SDK 36, Build Tools 36 and NDK 28.2.13676358. Install through SDK Manager, accept licences yourself and add Flutter and platform-tools to your PATH. The first build downloads dependencies. In PowerShell at the repository root run

```powershell
$env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk"
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
flutter doctor -v
./scripts/package.ps1
```

The test APK and source archive go to `out/`. The archive includes only committed content. For iterative work use `flutter run` in `apps/mobile`. The committed wrapper, package locks and CI workflow provide a clean Linux build. No Firebase files, provider keys or release keystore are required to build the guest app.

For the optional gateway use Node 24.16.0. From `services/ai-gateway` run `npm ci`, `npm run check`, `npm test` and `npm start`. Without private configuration the process listens on loopback with inference disabled.

## Project map

- `apps/mobile/lib` contains Flutter screens, local rules, the encrypted store and client adapters. Android sources include ML Kit and notification handling.
- `services/ai-gateway` contains TypeScript, versioned assistant instructions, provider adapters, access control, SQLite schema and tests.
- `packages/contracts` contains OpenAPI and a synthetic example.
- `infra` contains the Caddy and service configuration. `scripts` contains checks, packaging and estimates.

The project is private. Public release and licensing are pending owner review.
