# Dayleaf 1.2 · Private assistant

Working from 9722fd7790422af17804ae216a03eba6ac5bb650 on codex/private-dayleaf-assistant. The 1.1 preview remains the prior release. No owner signing configuration or Firebase client is available. Test signing and guest mode only.

1. Baseline on Windows passed SQLite migration, lockfile, analysis, 45 Flutter and 7 gateway tests. The previous signed run is archived under v1.1.0-rc.1. New regression tests reproduce stale ingredient matching, a missed fourth serum and export leakage. Run the 22-turn CPU suite separately.
2. Remove alternate routes. Validate encrypted migration, consent, offline evidence and domain tests. Critical safety, memory isolation, lookup approval, signing and data integrity must pass before release. Target 95% held-out supported and abstention quality. Never count a skipped check as a pass.
3. Run clean PR checks, signed Android QA, release from merged main only, and verify the downloaded assets.

## Development checks

Removed the alternate generation providers and gateway. The encrypted journal owns preference approval, chat retention and local access. No weight changes. The three failing regressions now pass alongside the original 45 tests. Live public XML and JSON lookups succeeded for four public terms on Windows. First synthetic decision run 965/1000. Corrected the fixture setup for same-role versus unrelated preferences and removed unintended unlocked morning steps in single-lock scenarios. Clarified the destination week for Sunday starts. Second run 1000/1000, including the now inspected holdout. These are scoped logic checks, not language model quality results. Android evidence is pending.

The first isolated [signed build](https://github.com/Abhi190702/dayleaf/actions/runs/50804814001) passed ABI installs, Qwen conversation in airplane mode, scheduler checks, Android transfer and removal. The memory harness failed on the Ask accessibility label. Rerunning against the pinned archive with the tab annotation accepted. 58 Flutter checks now pass. Added local arithmetic, date-bound draft permission handling and public-to-local label comparison. A separate system instruction for selecting fact IDs passed three CPU repeats. This only measures reference validity and cannot establish free-form accuracy.

The dedicated selector passed 3/3 repeats on one CPU packet. Raw shipping-prompt review was 7/22 correct, 3 partial and 12 misses. The app now intercepts supplied quantities, dates and label certainty through local checks and detects runaway repeated phrases. The new end-to-end Ask widget test passed all 12 matched turns. The signed Android follow-up confirmed Beta before forgetting and Alpha after forgetting, with a process restart each time. Its next issue was a test looking for a standalone hostname. The final harness checks the full public URL, result, ingredient follow-up and reaction. See [verification](docs/Verification.md) for scope. PR checks, signed release and redownload remain gated on observed results.

## Historical notes for earlier versions

## Qwen3 upgrade · 1.1.0+2 test candidate

Working branch `codex/qwen3-offline-release` from main `3e925289a2015c0db589e6ac16e7af97fcf52303`. Existing draft 490735884 remains untouched. No owner signing configuration is available. The only eligible delivery channel is an isolated preview. See [PR 2](https://github.com/Abhi190702/dayleaf/pull/2) for engineering and final test outcomes, [the verification ledger](docs/Qwen.md) for limits, and [private releases](https://github.com/Abhi190702/dayleaf/releases) for the authoritative list of published assets. No physical device connected.

- Clean pre-change checkout passed Flutter analysis, 25 Flutter tests, seven gateway tests and the SQLite migration check. Release measurements run in a clean detached worktree with temporary benchmark signing.
- The pinned INT4 file matched the publisher's metadata and local SHA-256 at 977,184,032 bytes. LiteRT-LM 0.21.0 Android ships x86-64 and ARM64 libraries. Inference verification pending.
- First release baseline failed during Java compilation. Flutter 3.44.4 left the debug integration test registrant in place with --no-pub. Regenerate the production registry, then recheck the lockfile. Host CPU inference completed 22 synthetic questions with significant arithmetic, date and language errors. Deterministic safeguards remain necessary.
- Offline Qwen, a separate preview identity and an explicit Android test workflow are on the feature branch. Release build and Android inference checks are in progress.
- First planner milestone passed 25 existing Flutter tests and 15 new Dart tests. This covers local constraints, calendar overlays, minute alarms, draft approval, rollback and adversarial text handling. Device-level checks remain separate.
- Baseline run 50752214959 passed. ARM64 39,704,118 bytes, x86_64 42,690,516, ARMv7 31,243,606, universal 103,820,172. Engineering run 50752342395 built optimized packages but its emulator could not allocate an 8 GiB data partition. Device verification now runs separately against an immutable artifact.
- A new widget test traverses the planner to durable apply and undo. Schema 1 encrypted roundtrip before and after the change passed. The combined suite has 42 tests.
- Flutter now passes 43 tests including meal review. Native Gradle testDebugUnitTest passed 3 tests after a Maven DNS retry. Standalone lint hit the debug plugin registry, so CI now checks it after a release build. Device-only CI also requires a runner disk cleanup before provisioning Google APIs.
- Qwen sizing run 50754161188 passed. ARM64 declined from 70,440,042 to 63,427,913 bytes with shrinking enabled. The model stays separate. Real Android inference and official signing are still pending.
- The 45-test Flutter suite passed with the rendered synthetic week previews and updated shopping limits. Native test count is three. Android guest setup, preview and approval reached Today. The earlier check missed the accessible period name prefixed by a numeric progress value. The driver now handles that Android representation.
- The pinned host model selected a real Dart-generated planner reference on its first attempt. Six native tests now pass including cancellation, overlapping work and retry. Android UI automation identified that tapping the active progress header registers a completion under the header. The driver now checks zero then one completed task and taps only an inactive selector.
- Run 50757861511 packaged and verified both signed ABIs. Android lint reported two errors. The app now declares AppAuth 0.11.1 directly and uses the Android permission constant. Lint is mandatory on the PR and trusted release. Disposable test jobs cover verified import separately from Wi-Fi transfer, restart and removal.
- Windows release lint passed with zero errors and 12 warnings. Debug Android run 50759773877 verified the model import and real CPU generation for initialization on API 35. The chat driver selected the introductory copy. The revised test targets the composer and records per-app storage, alarm times and cancellation. PR checks 50761609917 passed, including the fresh Flutter integration test and release lint. Run 50761603505 passed ARM64 via translation and Wi-Fi transfer, pause, retry and deletion. The original x86_64 chat test reached CPU readiness in 100,981 ms but hit the same composer targeting issue. The revised driver rechecks the identical signed files from artifact 17421902611.
- Engineering preview 17421902611 was checked independently on Windows. The [offline QA run](https://github.com/Abhi190702/dayleaf/actions/runs/50768742421) exercises the same signed bytes with the corrected driver. The final [release workflow](https://github.com/Abhi190702/dayleaf/actions/workflows/release.yml) rebuilds on a specific trusted main SHA, rechecks both the in-app transfer and offline import path, and gates publication on those outcomes. Normal PR checks remain read-only.
- No personal devices or existing AVDs are used in this upgrade.

## Earlier build



Private Android testing · 1.0.0+1 · 2026-12-20 UTC. Specification Edition 3 read through section 15. See [the draft pull request](https://github.com/Abhi190702/dayleaf/pull/1) for the exact build revision, test results and downloadable artefacts after each push. No public release, paid API calls or external deployment.

## Product milestones

1. Isolated private repository, locked Flutter and Node dependencies, first guest profile and five-tab navigation.
2. Added conditional onboarding and editable profile, product bottles, ingredient comparison, schedule generation and approval, tracking and dated review. Added custom habits, care-area check-ins, meals, exclusions, servings, quantities and a shopping list.
3. Added optional Android reminders, photo and label tools, an encrypted profile per local owner, app lock, password-based export and restore, CSV, owner deletion, dark mode and system text scaling.
4. Added selectable chat routes, opt-in context preview, history controls, cancellation, a validated hosted routine-time proposal, owner-funded gateway, invitations, reservations, operator and friend guides.
5. First GitHub run exhausted runner storage. Reclaimed space on the disposable CI runner. The next run produced a signed universal debug APK. Its ZIP and APK hashes matched. Android signing verification passed. The initial automation missed the welcome button. Reworked it for variable display sizes, Android accessibility dumps and completion after restart. The downloaded APK launched on a dedicated API 36 emulator. Guest setup, Skin selection and opening the generated step editor were observed. System UI stalls interrupted local automation. The clean CI run is the acceptance check for the complete journey. Added an owner signing workflow and SQLite migration check.

6. A fresh clone of c1c5e9a passed 20 Flutter tests, seven gateway tests and the migration check. Expanded the comparison workflow to filter by confirmed ingredient, highlight unresolved prices, compare two labels, preview overlap and add wish-list items. Improved the welcome screen for builds without Firebase and aligned weekly date controls. Both live smoke commands refused to run without authorisation.

## Verification status

| Component | Built and enabled | Evidence and outstanding work |
| --- | --- | --- |
| Offline journal | Yes | Flutter 3.44.4 analysis clean and 25 domain/widget tests passed including measured inventory reversal, meal portions, saved settings, changed labels and encrypted backup restore. SQLite multi-profile migration passed. |
| Google | Adapter built, disabled in default APK | No Dayleaf Firebase Android config. No verified identity, new or returning account, transfer or deletion test. |
| ChatGPT plan | Gated integration code, disabled | No approved private client or confirmed private resource contract. No browser return or inference tested. Free and paid eligibility both unverified. |
| Gemini Nano | Native availability check enabled | Requires eligible physical hardware. No offline model generation verified. |
| Owner OpenAI | Responses adapter built, paused | No authorised API project, deployment or budget. Direct, gateway and app inference unverified. |
| Owner Gemini | Gen AI adapter built, paused | Personal consumer use excluded. Requires appropriate allowed deployment, private registration and paid-service review. Direct, gateway and app inference unverified. |
| Offline guidance | Enabled | Deterministic library, reviewed label search, cost calculations and scheduling. No generated answers. |
| Gateway | Local only | Node 24.16.0, TypeScript check, formatting and seven tests passed. Local readiness reported storage available, no identity and no enabled provider. Contract and quota tests do not prove live inference. |

## Scope remaining

- No live AI acceptance cases, licensed product catalogue, verified shopping feed or automatic product identification from external sources. Matching uses entered labels and known stock. Hosted proposals currently change time limits only. No comprehensive chat formatting, citations or broad action toolkit.
- Test reminders, scans, lock, backup migration between physical phones, interruption, performance, accessibility and manufacturer-specific behaviour before wider use. Weekly review and food planning use local rules. Safety and food-allergy coverage need expert review.
- Configure only approved routes and run [the live evaluation checklist](docs/Verification.md). Protect owner workflows on main. A production signing identity, cross-version installation tests, licence decision and distribution approval remain with the owner.
