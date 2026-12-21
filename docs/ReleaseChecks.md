# Dayleaf 1.2 preview verification

Revision `@REVISION@` · [immutable build and device logs](https://github.com/Abhi190702/dayleaf/actions/runs/@RUN@)

This file is sealed at packaging time. Check the linked job results for the actual Android outcomes. A draft or an Actions archive alone is not a released build.

- The release build requires locked Flutter dependencies, static analysis, Flutter tests, source regeneration checks and the 1,000 synthetic decision fixtures. These cases measure application logic, not model accuracy.
- The APK inspector verifies package, version, SDK, ABI, signing certificate, release flags, archive contents, native runtime, ZIP and 16 KiB ELF alignment. See build-info.json for effective codes, signer, file and library sizes.
- The test channel gates publication on fresh Android 15 virtual installs, local onboarding, routine persistence, offline x86_64 Qwen generation after restart, weekly review and cancellation, model transfer and memory checks. ARM64 runs via ABI translation. No physical phone speed or Google sign-in claim.
- After publication the workflow compares downloads to staged hashes, verifies signatures again and repeats clean installs. Check the reinstall jobs before relying on the result.
- The model is separate. Public searches use a fixed term list. Source summaries have no clinical review. Keep care decisions under your control.

## Package hashes
