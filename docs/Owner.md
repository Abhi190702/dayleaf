# Owner setup

## Local development

Use Flutter 3.44.4, JDK 21, Android SDK 36 and build-tools 36.0.0. Run Flutter commands in `apps/mobile`. Run the [verification suite](Verification.md) before packaging. Without a Firebase client, the app offers the local guest path. The pinned model is optional. There is no provider key to provision.

## Google identity

Follow [Firebase Android setup](https://firebase.google.com/docs/android/setup) and [Flutter federated authentication](https://firebase.google.com/docs/auth/flutter/federated-auth). Enable Google in your own Firebase Auth project. Register the exact Android package and certificate SHA-1 and SHA-256 for every build you plan to use. Refresh the Android client after enabling Google. Provide a web OAuth client and a matching Android OAuth registration. No Gmail, Drive, contacts or AI permission is required.

| Build | Package | Configuration |
| --- | --- | --- |
| Local debug | app.dayleaf.dayleaf.dev | Private android/app/src/debug/google-services.json |
| Test prerelease | app.dayleaf.dayleaf.preview | Clean CI has no client and uses a new test signer |
| Protected owner | app.dayleaf.dayleaf | Private android/app/src/release/google-services.json restored by the protected job |

Never commit client configuration, service accounts or signing material. For a locally configured build use `apksigner verify --verbose --print-certs FILE.apk` and run `python scripts/verify_google_client.py PATH PACKAGE SHA1` at the repository root. Configuration validation cannot establish a successful sign-in. Check with an authorised Google account, verify the UID is stable after reopening, cancel once, sign out, test guest isolation, reconnect, and check a second account separately. Test deletion only with a disposable identity.

## Release process

Use a scoped branch and draft PR. Require the static checks, regeneration, Flutter tests, Android unit tests, debug install, integration test and release lint. Review the diff, resolve failures, respect branch protection and merge via GitHub. Do not generate trusted bytes from a PR checkout.

Dispatch **Publish verified Android preview** on main for the exact reviewed merge SHA. Inputs for this cycle are `revision=<full merged SHA>`, `tag=v1.2.0-rc.1`, `channel=test`, `targets=both`. Confirm the tag and release are unused. The job creates a temporary RSA signer on a disposable runner. It builds split release APKs, checks each package and hashes the complete staged asset set. Test jobs consume the same signed files. Only the publisher can write a release. It checks the repository, revision, tag, assets, public state and downloaded checksums. Independent reinstall jobs download again on clean Android 15 virtual devices. A mismatch requires investigation. Never replace a published file with different bytes. Use a new build number and unused tag for a correction.

The [owner workflow](../.github/workflows/owner.yml) is separate. Require explicit owner and real-device approval before enabling stable signing. Protect the `owner-signing` environment with trusted reviewers, store the existing `KEYSTORE_BASE64`, `DAYLEAF_KEY_ALIAS`, `DAYLEAF_STORE_PASSWORD`, `DAYLEAF_KEY_PASSWORD` and optional `ANDROID_FIREBASE_BASE64` as protected secrets and the expected certificate digest as `OWNER_CERT_SHA256`. Retain the established signing identity. Never put it into preview CI. See [Android signing](https://developer.android.com/studio/publish/app-signing) and [GitHub release management](https://docs.github.com/en/repositories/releasing-projects-on-github/managing-releases-in-a-repository).

## Recovery

Keep encrypted journal exports and passwords separate. Test restoration on a disposable profile before moving devices. Compatible upgrades require a matching package and signer and increasing version code. Old provider conversations stay read-only on compatible upgrades. No remote account can recover a lost local memory key. Uninstalling, clearing data, restoration or deleting the profile can permanently remove memories and chats.
