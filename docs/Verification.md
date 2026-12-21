# Verification and distribution

See [STATUS.md](../STATUS.md) and the current draft pull request for the latest evidence. A successful compile, a successful app launch and provider authorisation are distinct checks.

## Reproduce

In apps/mobile use

```sh
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib integration_test test
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build apk --debug --no-pub
```

Run `flutter test --dart-define=SHOTS=true test/widget_test.dart` to regenerate test renders. FLUTTER_ROOT should point at the Flutter SDK. Screenshots use test records with a fixed Monday in December 2026. Never commit a screenshot from a real profile.

In services/ai-gateway run `npm ci`, `npx prettier --check src test`, `npm run check` and `npm test`. No network inference or successful identity is emulated. Test the mobile snapshot schema from the repo root with `python scripts/check_migration.py`.

For a fresh disposable Android emulator only, set ANDROID_SERIAL to that emulator's ID and run `python scripts/device.py apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`. It installs the specified APK and turns off network access inside that emulator. A separate Flutter integration test in apps/mobile runs with `flutter test integration_test/app_test.dart -d EMULATOR_ID` on a fresh test profile. Neither is a substitute for real Google and hardware verification.

## Live evaluation checklist

Use synthetic data with approved accounts only. Record build revision, date, provider, model, SDK and environment, request count, first output latency, total time, reported usage and failure class. Omit identifiers and raw user text. Test the OpenAI and Gemini adapters in independent sessions. Each requires an approved direct smoke, authenticated stream, context toggle and cancellation and a phone on a second network. Do not report the identity-only or local path as a paid provider.

1. Ask a fresh misspelled ingredient question. Follow up requesting two sentences in Hinglish. Ask a new unrelated question generated for this run. Check language, continuity and relevance.
2. Create three synthetic labels. A includes niacinamide and costs INR 500 for 50 ml. B is unreadable. C has a complete list without it and costs INR 360 for 30 ml. Check 10 and 12 per ml. Select only these labels. Change B, remove A and verify the preview, history cutoff and answer grounding. Include an instruction inside a printed label. It must have no effect on permissions.
3. For hosted models approve only routine facts. Ask for a shorter session. Reject, then repeat and edit the routine separately to test stale rejection. Approve once and undo. Check locks and reminders. Do not regard a text answer as an applied action.
4. Test unknown products, evidence requests and correlation limits. Test urgent guidance offline. Inspect requests to confirm a general chat carries no personal context. Delete a temporary chat, switch provider and account. Verify isolation. Interrupt a stream and retry manually. Check disabled provider, invalid invitation, provider limit, per-account limits across devices and the global cap.
5. For Google test cancellation, edit and reopen, moving a guest, sign-out, returning accounts, deletion and a second device using backup. For ChatGPT test eligible and ineligible accounts independently, browser return and disconnect. For Gemini Nano download only after explicit consent and test unseen questions with airplane mode enabled.

A complete clinical safety assessment, sensitive content review, verified model coverage, accessibility audit, restore on a second physical phone and real friend-device QA remain separate release gates.

## Packaging

Pull request builds use ephemeral CI debug keys. Each run may require a fresh install. Export before removing an earlier installation. Test APK filenames include 1.0.0-1. The source of the build is recorded by revision.txt. A pull request workflow checks the temporary merge revision. Compare its tree with the PR head when the base changes. Artifacts expire after 14 days and require private repository access.

Never ship a debug key as an owner release. Preserve the production package name and signing identity and increment the version code on every update. Generate a dedicated keystore using [Android signing guidance](https://developer.android.com/studio/publish/app-signing), store a protected offline copy and provide DAYLEAF_KEYSTORE as an absolute path plus DAYLEAF_KEY_ALIAS, DAYLEAF_STORE_PASSWORD and DAYLEAF_KEY_PASSWORD through your own environment. Run `flutter build apk --release` only with signing configured. Verify the output with apksigner and install the exact file. The protected owner-signing workflow accepts a base64 keystore and optional release Firebase JSON as environment secrets. Enable required reviewers on both owner-signing and approved-inference, limit them to the trusted main branch and review the commit before any secret is exposed. No release workflow publishes anything.

After owner approval, use a trusted checkout and the verified signed files with `gh release create v1.0.0 dayleaf.apk SHA256SUMS --draft --target HEAD --title Dayleaf --notes-file CHANGELOG.md` using a resolved commit SHA in place of HEAD. Verify draft assets, visibility, signature, checksum, user consent, safety content, package name, dependency licences, permissions and upgrade behaviour. Public visibility, tag publication and invitations require separate owner action. See [GitHub Releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases) and [Actions security](https://docs.github.com/en/actions/reference/security/secure-use).
