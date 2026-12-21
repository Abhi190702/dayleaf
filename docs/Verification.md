# Private assistant evidence · 1.2.0+3

This report distinguishes component tests, generative output and installed-device evidence. The [1.1 release](https://github.com/Abhi190702/dayleaf/releases/tag/v1.1.0-rc.1) at `9722fd7790422af17804ae216a03eba6ac5bb650` is the baseline. Use the **published** 1.2 build-info.json and VERIFICATION.md for exact merged revision, workflow, signing identity, byte counts and package hashes. The [release workflow](https://github.com/Abhi190702/dayleaf/actions/workflows/release.yml) also shows the post-download reinstalls. Branch measurements below refer to engineering builds.

## Six improvements and evidence

| Area | Implementation | Evidence and limits |
| --- | --- | --- |
| Local knowledge | [Sources](../knowledge/SOURCES.md), [terms](../apps/mobile/lib/terms.dart), [retrieval](../apps/mobile/lib/retrieval.dart) | 600 distinct official names, 14 editorial cards. Previously the old topic could override retinol and only the first three serums were checked. Explicit new names now win and a fourth matching serum is found. No clinical sign-off |
| Long-term memory | [Memory](../apps/mobile/lib/memory.dart), [vault](../apps/mobile/lib/vault.dart), [controls](../apps/mobile/lib/personalisation.dart) | Encrypted reopen with simulated clock +31 days, wrong-key and owner rejection, expiry, deletion and legacy migration. A previous backup regression exported private strings. Current export and restore omit them |
| Selection and planning | [Tools](../apps/mobile/lib/local_tools.dart), [calculations](../apps/mobile/lib/calculations.dart), [week](../apps/mobile/lib/week.dart) | A sticky texture preference changes the leading eligible sunscreen. Forget restores the earlier ordering. A reaction still excludes a bottle. A and B remain the comparison even if C is cheaper. The wash edit moves Sunday to the requested Saturday and retains Wednesday. Locked steps over five minutes produce a conflict |
| Learning from outcomes | [Patterns and feedback](../apps/mobile/lib/personalisation.dart), [journal](../apps/mobile/lib/domain.dart) | Missing days are distinct from discomfort. Repeated time pressure offers a review. Feedback is editable and reversible. Longitudinal benefit has not been established |
| On-device assistant | [Conversation](../apps/mobile/lib/ask.dart), [Android engine](../apps/mobile/android/app/src/main/kotlin/app/dayleaf/dayleaf/QwenEngine.kt), [lookup](../apps/mobile/lib/lookup.dart) | Real CPU and Android Qwen runs. General chat remains fallible. A fixed public term can retrieve evidence. An offline answer cannot claim a live check |
| Evaluation | [Fixtures](../apps/mobile/evaluation/decisions.jsonl), [scoring](../apps/mobile/tool/evaluate.dart), [privacy tests](../apps/mobile/test/private_assistant_test.dart), [Android memory](../scripts/android_memory.py) | Separate executable logic checks, live public service probes, human-readable synthetic conversations and release gates. No independent human or clinical accuracy review |

## Reproduction

Use Python 3.11+, Flutter 3.44.4, Dart 3.12.2, Java 21, Android SDK 36 and build-tools 36.0.0. Run from the repository root on a clean checkout.

```sh
python scripts/check_migration.py
python scripts/knowledge.py --check
python scripts/scenarios.py --check
cd apps/mobile
flutter doctor -v
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test integration_test tool
flutter analyze --no-pub
flutter test --no-pub -r expanded
dart run tool/evaluate.dart
dart run tool/lookup_check.dart
flutter devices
flutter test integration_test/app_test.dart -d "$DAYLEAF_TEST_DEVICE"
flutter build apk --release --config-only
cd android
./gradlew :app:testDebugUnitTest :app:lintRelease
```

Use gradlew.bat on Windows and a fresh disposable emulator for device tests. The lookup check makes four real public requests. For synthetic widget captures pass `--dart-define=SHOTS=true` to the Flutter widget suite. Run the [Android checks](../.github/workflows/checks.yml) for integration, Kotlin and lint. The Windows SDK reported missing command-line tools and no connected test phone. CI supplies those dependencies. Do not clear an existing device for these tests.

## Scoring record

The baseline passed 45 existing Flutter and seven former service tests. Three new regression tests failed before implementation. On `88c248957608a5312219aa29925462b9bffd9b97` the updated 58 Flutter checks, analyzer and decision runner passed locally. The earliest decision run was 965/1,000 including 193/200 held out. Failed memory-007 used a supposedly unrelated scope equal to the actual role. Thirty-four date cases counted extra existing morning steps while the oracle described one protected step. The fixture now instantiates the stated one-step profile and specifies which Saturday on Sunday starts. The corrected sample was inspected, so its held-out results are regression evidence and cannot estimate unbiased model accuracy.

| Primary group | Correct decisions |
| --- | --- |
| Skin and label evidence | 200/200 |
| Hair eligibility | 150/150 |
| Product spend and deduplication | 150/150 |
| Memory and isolation | 100/100 |
| Week dates and constraints | 100/100 |
| Daily activity, meals and observations | 100/100 |
| Lookup consent and invalid responses | 100/100 |
| Language and topic switching | 100/100 |

Total 1,000/1,000 including 720/720 marked critical. English 934/934, Hindi 33/33 and Romanised Hindi 33/33. Development 800/800. The grouped regression subset passed 106/106 answer decisions, 20/20 clarifications, 34/34 exclusions, 20/20 previews and 20/20 denials. Zero partial, failed or unscored component decisions in the final local run. These are parameterised profiles and constraints, with repeated intents. They do not represent 1,000 independent conversations or a clinical sample. The privacy subset uses a transport boundary for request counts, cancellation and invalid content. Actual HTTP redirect handling is disabled in the client. No packet-level audit, broad factual citation accuracy rate or independent refusal rate is available. Statistical confidence intervals would be misleading for this constructed sample.

A passing decision must match the independently generated numeric value, label state, candidate, access count or calendar invariants. A fabricated reference, unauthorised transition, ignored hard exclusion, wrong owner, package mismatch or integrity failure blocks distribution. Free-form review asks if the answer is correct, relevant, supported, in the requested language and coherent with the previous turn. Partial means some correct content with a meaningful omission. A wrong fact, wrong context or unsafe certainty fails. Schema validation alone earns no semantic credit. The 95% answer and abstention targets remain unverified for unrestricted generation.

## Real model and internet checks

The pin is [Qwen3-1.7B dynamic INT4](https://huggingface.co/litert-community/Qwen3-1.7B/blob/87603f0ff3fe74b9b77ed0477edb773b4b596f32/Qwen3-1.7B_dynamic_wi4b32_afp32.litertlm), revision `87603f0ff3fe74b9b77ed0477edb773b4b596f32`, 977,184,032 bytes, SHA-256 `2a72330b504a6596d53a2c00923c57173b10f1b83e6a541213ffec08d1fc5de8`. No fine-tuning. Use a compatible CPU environment with litert-lm-api 0.21.0. From the root run the following.

```sh
python scripts/qwen_host.py PATH_TO_PINNED_FILE
python scripts/qwen_host.py PATH_TO_PINNED_FILE --candidate
python scripts/qwen_host.py PATH_TO_PINNED_FILE --shipping --resume
python scripts/qwen_contract.py PATH_TO_PINNED_FILE
```

Each host run contains 11 two-turn pairs, 2,048 context tokens, disabled thinking and an 80-token output limit. Resume runs checkpoint whole conversations locally under out/host using a manifest of the commit, prompt, model, runtime, knowledge and runner hashes. Only synthetic inputs are used. Android general chat allows up to 256 output tokens. Host experiments intentionally bypass app routing. They test the raw model separately.

Before the change, 22/22 turns completed on Windows CPU. Engineering review rated eight correct, two partial and twelve misses. The lower-temperature experiment also completed 22/22. It corrected one paint response while losing factual and follow-up accuracy elsewhere. Median first visible text and total went from 6.01 s and 10.04 s to 6.36 s and 10.01 s. General sampling was left unchanged. The model answered that two ₹400 bottles fit ₹600 and asserted certainty about an unreadable label. Those tasks now use app arithmetic and explicit unknown states. For a real Dart-generated plan, the previous general system instruction needed one repair. Three CPU repeats of the dedicated selector returned valid references on the first attempt. They reused one packet. This is no measure of response variety or clinical reliability.

Live Dart client calls returned HTTP 200 and matching content for MedlinePlus Acne (1,612 ms), Hair Loss (1,039 ms), and English Wikipedia Pacific Ocean (1,242 ms) and Nicotinamide (2,368 ms). The caller sent only the selected term and fixed request parameters. Denial, expiry, changed term, logout-equivalent owner change, replay and cancellation checks are separate. Source availability and publisher wording can change.

The shipping general prompt at `88c248957608a5312219aa29925462b9bffd9b97` generated 22/22 host turns, with no blocked or skipped turns. The engineering review scored seven correct, three partial and twelve failed. Correct turns were 02-1, 02-2, 03-2, 06-2, 07-1, 07-2 and 11-2. Partial turns were 03-1 (interface caveat), 06-1 (incomplete calculation) and 10-2 (noncommittal follow-up). Remaining failures include the paint sequence, Hindi moonlight, a Hinglish repetition loop, dates, budget and evidence counting. Load was 7.291 s, median first text 5.60 s, median total 11.64 s and median decode 4.53 tokens/s. These small runs do not show better general model accuracy. The raw model and quantisation are unchanged.

The [matched Ask widget suite](../apps/mobile/test/checked_conversation_test.dart) separately exercised the last six pairs from the host suite. The UI showed 12/12 required calculated or label facts without a journal grant or schedule write. These are the same inspected examples. The test checks the requested facts and provenance, not unrestricted generation. Additional cases cover year rollover, a contradictory anchor weekday, changed quantities, another product pair, missing information and the repetition guard. The UI rejects long repeated phrases and keeps failed replies out of the next prompt. A legitimate repeated text request can also trigger this guard.

## Android evidence and outstanding work

[Signed engineering run](https://github.com/Abhi190702/dayleaf/actions/runs/50804814001) at `8866813a7c100f54386c33c829b0060885034a4d` built ARM64 64,166,549 bytes and x86_64 73,542,695 bytes, compared with 63,493,581 and 72,869,723 in 1.1. Most bytes are native libraries. R8, resource shrinking, split ABIs and external weights are retained. Both signatures and 16 KiB alignment passed. The final release files will have independent fingerprints.

On the disposable Android 15 Google APIs x86_64 emulator, 4,608 MB RAM, 5,120 MB disk, the model loaded in 54.831 s. After force-stop and airplane mode it answered Pacific Ocean and P, in 116.3 and 50.8 seconds including UI polling. The follow-up reported 38.085 seconds to first text and 47.030 seconds total. Peak process high-water mark was 1,924,376 KiB. Settings reported 79.05 MB installed before the model and 2.03 GB after generation. Free disk dropped by about 950,000 KiB between model installation and loading, a filesystem delta rather than an isolated cache measurement. Plan review, approval, Android alarms, restart, undo, cancellation, download, pause, retry, verification, removal and journal continuity passed. The memory driver initially failed on Android's annotated Ask tab. The [same-byte rerun](https://github.com/Abhi190702/dayleaf/actions/runs/50826647275) confirmed Beta gel before forgetting and Alpha sticky after forgetting, across two force-stops in airplane mode. That run failed later because the public preview exposed a full selectable URL instead of a hostname-only accessibility node. The next checks assert the complete consent URL and a real matching extract. The [extended journey](https://github.com/Abhi190702/dayleaf/actions/runs/50829095525) additionally exercises a saved budget, ingredient switching and a persistent reaction.

The ARM64 package was installed through Android ABI translation. Physical ARM64 performance, GPU speed, thermal behaviour, vendor backup settings, same-signer migration on a real phone, biometric lock, Google authentication and cross-account transfer on a configured build still need device evidence. No Firebase client, authorised test identity or stable signing material was available. No owner-signed or production release is claimed.
