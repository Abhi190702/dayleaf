# Dayleaf

Dayleaf keeps routines, products, meals and progress in an encrypted journal on your Android device. Open **Use on this phone** without an account. **Continue with Google** is the only sign-in on configured builds. Google provides identity only.

[Install the private preview](https://github.com/Abhi190702/dayleaf/releases) · [Getting started](docs/Friends.md) · [Evidence and gaps](docs/Verification.md) · [Privacy](docs/Architecture.md) · [Build and signing](docs/Owner.md) · [Status](STATUS.md)

## Android 1.2 test track

Choose the **arm64-v8a** asset on a compatible phone running Android 8 or later. The **x86_64** asset is for compatible emulators. Use a signed-in GitHub account with repository access. Only install from a published release. Preview signatures change between runs. [Read the backup warning first](docs/Friends.md). This preview has no configured Google client.

<img src="docs/screens/today.png" width="210" alt="Synthetic morning journal"> <img src="docs/screens/ask.png" width="210" alt="Ask with on-device and permission controls"> <img src="docs/screens/product.png" width="210" alt="A synthetic product record"> <img src="docs/screens/progress.png" width="210" alt="Progress and feedback">

- **Today** records a completion, skip or actual product use. **Care** builds a reviewable seven-day plan with time limits, locked steps, wash days, reminders and undo.
- **Shelf** stores actual bottles, variants, texture, price, units and labels. **Progress** separates observed days from missing check-ins.
- **Ask** can check labels and calculations without the model. **On-device AI** optionally installs [Qwen3 1.7B INT4](https://huggingface.co/litert-community/Qwen3-1.7B) for conversation and local fact selection. The 977,184,032-byte download is separate. Allow at least 3 GB free. Speed and memory requirements vary. General answers can be wrong.
- **Memory on this phone** lets you approve, correct, pause and forget a preference. Saving, using memory, access to journal groups and internet lookup have separate switches. Defaults are off. Each search needs a fresh review.

English is the primary UI language. Selected rules support Hindi and Hinglish. General generation in either language remains variable. English-only public reference lookup is optional. Read the [source record](knowledge/SOURCES.md) and [third-party notices](THIRD_PARTY.md). Medical, translation and physical hardware reviews are outstanding.

## Development

Use Flutter 3.44.4, Dart 3.12.2, JDK 21, Android SDK 36 and Python 3.11+. From the root run the [verification commands](docs/Verification.md). The app is under [apps/mobile](apps/mobile). No hosted generation service, paid AI key or second AI identity is needed. Prior release reports are historical.
