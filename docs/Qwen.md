# Archived Qwen3 evidence for 1.1.0+2

This historical report predates 1.2. Use [current results](Verification.md) and [current setup](Owner.md).

The implementation is in [PR 2](https://github.com/Abhi190702/dayleaf/pull/2). This record separates device-specific checks from deterministic Dart tests. The version number alone never proves a release was published.

## Model identity

[Google LiteRT Community model card](https://huggingface.co/litert-community/Qwen3-1.7B) · [Exact publisher object](https://huggingface.co/litert-community/Qwen3-1.7B/blob/87603f0ff3fe74b9b77ed0477edb773b4b596f32/Qwen3-1.7B_dynamic_wi4b32_afp32.litertlm) · [Upstream licence](https://huggingface.co/Qwen/Qwen3-1.7B/blob/main/LICENSE) · [Android runtime](https://ai.google.dev/edge/litert-lm/android)

The file `Qwen3-1.7B_dynamic_wi4b32_afp32.litertlm` at revision `87603f0ff3fe74b9b77ed0477edb773b4b596f32` is 977,184,032 bytes. Independent local and CI downloads matched SHA-256 `2a72330b504a6596d53a2c00923c57173b10f1b83e6a541213ffec08d1fc5de8`. The model is an optional user download. Git, APKs and release attachments exclude it.

## Reproduction and observations

Windows x64 CPU with litert-lm-api 0.21.0, 2,048-token context, disabled thinking, 80 output tokens. Run `python scripts/qwen_host.py PATH_TO_MODEL` in that environment. The local model completed all 11 synthetic two-turn conversations. Load took 16.792 seconds. Across 22 turns the median first visible text was 9.23 seconds and median completion took 14.16 seconds. Median reported decode was 2.67 tokens/s. The largest sampled working set was 1,653,284,864 bytes. This sample is a lower bound on peak use.

The prompt about A listing nicotinamide and B having an unreadable label yielded “A lists niacinamide.” The follow-up incorrectly asserted that B contained none. The model also gave the wrong dates, accepted two 400-rupee bottles against a 600-rupee cap, and sometimes switched languages. A correct general answer was “A stack follows LIFO (last in, first out), while a queue follows FIFO (first in, first out).” Treat these as observations about this host run. They do not certify any Android environment. Personal results come from validated Dayleaf calculations.

I classified the answers for factual content and relevance to each prompt. A follow-up that depended on an incorrect first answer counted as a miss unless the follow-up was independently correct. The 22 responses included 8 clear passes, two partial answers and 12 misses. This is a single small, unseeded run. It measures the unguarded model, separate from Dayleaf’s record validation.

| Prompt pair, in script order | First | Follow-up |
| --- | --- | --- |
| Paint and fruit | Incorrect colour | Depended on incorrect colour |
| Stack and queue | Pass | Pass |
| Java interface | Pass | Pass |
| Moon in Hindi | Incorrect | Repeated the error |
| FIFO in Hinglish | Partial, English only | Partial, awkward example |
| Cost per ml | Pass | Compared total incorrectly |
| Label alias | Pass | Guessed the unreadable label |
| Wednesday and Sunday | Wrong dates | Pass |
| Total purchase budget | Incorrect | Incorrect |
| Locked step | Wrong language | Incorrect |
| Comfortable days | Incorrect | Pass |

The pre-change checkout passed `flutter analyze`, 25 Flutter tests, 7 gateway tests and the SQLite migration. The first Android release baseline failed due to stale development plugin registration after using --no-pub. The corrected workflow refreshes the release registry and checks the lockfile. On Windows `gradlew.bat :app:testDebugUnitTest` passed three tests after a transient Maven hostname failure. Direct lint with a debug registrant failed. The Android engineering workflow now invokes release lint after generating the production plugin list.

A separate run of `python scripts/qwen_contract.py PATH_TO_MODEL` sent a real Dart-generated synthetic skin plan packet to the same pinned CPU engine. The app accepted the first selection through its strict decoder. It highlighted the draft with zero conflicts and seven days of changes. No plan was saved. The Windows CPU runtime created a 973,562,840 byte XNNPACK cache alongside the model. Reserve extra space for platform-specific runtime files.

## Comparable sizes

[Baseline](https://github.com/Abhi190702/dayleaf/actions/runs/50752214959) at `3e925289a2015c0db589e6ac16e7af97fcf52303` and [Qwen sizing](https://github.com/Abhi190702/dayleaf/actions/runs/50754161188) at `d232fe297b86cf1bc395097ffed7510219325158` ran on Ubuntu 24.04 with JDK 21, Flutter 3.44.4, release mode, temporary RSA-3072 signing and ABI splits. These are engineering measurements. The final release manifest records its own measurements.

| ABI | Original release bytes | Qwen unshrunk bytes | Qwen optimized bytes | Shrinking savings |
| --- | ---: | ---: | ---: | ---: |
| arm64-v8a | 39,704,118 | 70,440,042 | 63,427,913 | 9.95% |
| x86_64 | 42,690,516 | 79,881,724 | 72,869,591 | 8.78% |
| armeabi-v7a | 31,243,606 | 47,987,522 | 40,975,389 | 14.61% |
| Universal | 103,820,172 | Unmeasured | 166,571,201 | Unmeasured |

The old developer debug APK was 212,966,672 bytes, distributed in a 109,804,212 byte CI ZIP. Neither is a release comparison. The ARM64 engineering APK was 63.43 decimal MB. It added 23.72 MB to the pre-upgrade release. Native libraries occupied 57,997,280 bytes, DEX 2,420,270, scanner assets 2,200,671, Flutter assets 120,256, fonts 6,957 and resources 503,511. Both 64-bit splits passed alignment checks including 16 KiB ELF load segment alignment. The 32-bit split lacks the Qwen runtime and is excluded from distribution. Flutter single-target size analysis and a dependency report are in the sizing run.

## Acceptance ledger

| Case | Automated coverage and gaps |
| --- | --- |
| A01 | Host inference verified separately. See Android run notes below. |
| A02 | Two paraphrases including Romanised Hindi preserve parsed limits, days and times. Language quality varies. |
| A03 | Typo and follow-up resolve to reviewed alias and unknown label respectively. |
| A04 | Exact minor-unit arithmetic, per-bottle cap, alternatives and total overrun. |
| A05 | Bottle and unit costs, with a unit mismatch guard. |
| A06 | Missing evidence, paused, exhausted, adverse, excluded and expiring bottles. |
| A07 | Injected local 21 December 2026, one Sunday moved, following Wednesday intact. No physical timezone test. |
| A08 | Recreated local journal, 07:30 and 20:30 and suppression of completed reminders. OS clock change outstanding. |
| A09 | Protected six-minute step forces an explicit one-minute conflict. |
| A10 | Draft, apply, repeated confirmation, stock after real use and undo. Widget journey in Care. |
| A11 | Owner, shelf, changed label, expiry, preferences and deleted item rechecked. |
| A12 | Simulated storage exception and overlapping saves. Android permission denial still requires device evidence. |
| A13 | Range, redirect, file-length and integrity safeguards tested in part. Low-memory and power-loss matrix incomplete. |
| A14 | Request IDs, cancellation and cleared group permissions. No live second account. |
| A15 | Weights and journal have separate storage. Device proof tracked separately. |
| A16 | Unrelated prompts request no personal tools. Java question exercised on host. |
| A17 | Untrusted label excluded from prompt. Unknown tool, keys and references rejected. |
| A18 | Two comfortable logs and five missing days reported independently. |
| A19 | Schema 1 encrypted roundtrip before and after calendar change, plus existing backup and migration tests. Physical in-place update untested. |
| A20 | Escalation before inference, treatment routing and uncertainty. Clinical review outstanding. |

## Android evidence

The first engineering run and the first detached Google APIs attempt lacked space for the emulator partition. A separate device runner reclaims space before AVD creation. The existing personal AVD is outside these tests. The first Google APIs UI checks exposed a numeric prefix on the active period and an overlapping progress panel. The driver now taps an inactive selector only and verifies the count both before and after logging. The first post-build lint found the manifest's AppAuth activity missing from the app compile path. The app now explicitly depends on the plugin's AppAuth version and verifies notification permission before delivery.

[Android debug run](https://github.com/Abhi190702/dayleaf/actions/runs/50759773877) used the immutable universal developer APK from [PR checks](https://github.com/Abhi190702/dayleaf/actions/runs/50755957361). Android 15 Google APIs x86_64 with 4,608 MB configured RAM and a 5,120 MB data partition confirmed offline guest approval, one completion out of three, restart, import, verification, and CPU generation during engine initialization in 120,719 ms. After activating airplane mode and restarting, the Android driver selected the introductory caption instead of the composer. That run did not verify a chat. The driver now identifies the composer by both adjacent buttons and checks timed Android alarms.

[PR run 50761609917](https://github.com/Abhi190702/dayleaf/actions/runs/50761609917) passed from a clean checkout. The gateway job ran the pinned npm install, format, type checks, 7 tests and the SQLite migration. Android passed lockfile enforcement, debug packaging, formatting, analysis, 45 Flutter tests, 6 native tests, a fresh guest APK install and restart, then the separate Flutter Hair-only integration test and release-mode lint. Commands and exit status are in the linked steps. Windows release lint also passed with 12 warnings.

[Signed engineering preview](https://github.com/Abhi190702/dayleaf/actions/runs/50761603505) at `49411f5c6466f6fa9d1f42a5d845c43d0e1b038f` produced artifact 17421902611. Selected packages measured 63,493,581 bytes (ARM64) and 72,869,723 (x86_64). Both were rechecked locally with Build Tools 36 apksigner and SHA-256. The Android 15 emulator exposed x86_64 and translated ARM64. The [ARM64 test](https://github.com/Abhi190702/dayleaf/actions/runs/50761603505/job/156650194302) verified the installed ABI, profile, edit, approval, one logged task and cold restart. The [transfer test](https://github.com/Abhi190702/dayleaf/actions/runs/50761603505/job/156650194243) verified an in-app Wi-Fi download, pause, retry, digest, removal, preserved completion and offline guidance on x86_64. The original import job reached CPU readiness in 100,981 ms before the same driver error. The [composer retest](https://github.com/Abhi190702/dayleaf/actions/runs/50768742421) checks the exact same bytes.

For the released revision, use the [release runs](https://github.com/Abhi190702/dayleaf/actions/workflows/release.yml) and match the commit in build-info.json. The test channel requires a fresh in-app transfer, a separate verified import with live offline conversation, plan preview, Apply, timed alarms, restart, Undo and cancellation. It also requires an installation check per published ABI. Reinstallation from the GitHub asset is a separate post-publication job. The app uses Android secure windows, so screenshots may be redacted. The test runner also captures synthetic accessibility text. [Care](screens/week-care.png), [editor](screens/week-editor.png) and [review](screens/week-review.png) are actual Flutter widget renders using synthetic data.

Physical ARM64, hardware acceleration and live Google, Nano, ChatGPT plan, OpenAI and Gemini authorizations are unavailable. No cloud requests or production credentials are used to prove offline inference.
