# Install and try Dayleaf

## Installing a 1.1 preview

Go to [private GitHub Releases](https://github.com/Abhi190702/dayleaf/releases) with an account that has access. Check the tag and the test status. Under Assets, use a file ending in `-arm64-v8a.apk` for a supported 64-bit ARM phone. An x86_64 emulator package will not work on a regular ARM phone. If no matching APK is listed, no compatible release is available. The automatic source archives are for developers. Compare SHA-256 against the entry in SHA256SUMS before opening the file. Windows users can run `Get-FileHash -Algorithm SHA256 -LiteralPath <downloaded-file>`.

A preview installs as `app.dayleaf.dayleaf.preview`. Each test release uses temporary signing and may require uninstalling a prior preview. Back up through Profile before uninstalling. Restore from an encrypted export if moving from the separate .dev app. Check that product counts and logged uses match before removing your original installation.

## Optional Qwen

- In Ask, open AI connections. Plan for about 2.2 GB free plus room for Android and your records. Cache sizes vary by device. Use Wi-Fi, keep the app open and choose Download Qwen3. If you already have the exact [publisher file](https://huggingface.co/litert-community/Qwen3-1.7B/resolve/87603f0ff3fe74b9b77ed0477edb773b4b596f32/Qwen3-1.7B_dynamic_wi4b32_afp32.litertlm), choose Import. A file kept in Downloads takes up additional space.
- After verification tap **Load and test Qwen3**, then **Use Qwen3**. Try a new question and a follow-up in airplane mode after reopening the app. Review the route shown above the chat. Grant only relevant context, then ask for a week of five-minute mornings with reminders at 07:30. Inspect the dates, apply selected changes and find Undo in Care.
- If space is low, clear the incomplete transfer or remove the model in AI connections. Your journal stays local. Choose Offline guidance to use the library and planner without inference. If a problem persists, share Android version, ABI and a redacted error with the owner. Never send raw logs, chats, private photos, backups or passwords.

## Basic walkthrough

1. On Android 8 or later, open the APK from Files. If prompted, permit that trusted source to install apps, install Dayleaf, then turn the permission back off. The developer debug package is `app.dayleaf.dayleaf.dev`. A test signature is unsuitable for production distribution.
2. Choose **Use on this phone**. You can skip setup or select only Skin and Hair. Set your morning minutes and wash days. Select **Use this plan** after reviewing it. You can change anything from the profile button.
3. On **Shelf**, add a cleanser. For an inventory test, use an invented name, 100 ml and 2 ml per use. Only confirm an actual printed label and directions that you have read. Unconfirmed products stay out of automatic suggestions. In **Compare & discover**, try an ingredient and a budget. Select two labels and press **Compare selected** for shared ingredients and compatible price units. **Save for later** creates a wish-list item when you save the form.
4. Open **Care → Suggest a plan**. Review each step, its timing and which bottle is selected. The first plan starts today. Later changes take effect tomorrow. To test today's stock immediately, add the bottle during initial setup before approving your first plan. A completion changes 100 ml to 98 ml. Tap again to undo. Check the dated usage on the product page.
5. Log comfort from **Today**. In **Progress**, select a period or department. Missing days have no rating. In **Care → Food** fill open meals, change portions and review shopping quantities. Always verify food and product labels yourself.
6. **Ask** starts with offline guidance. Search a label, an ISO date such as 2026-12-21 or a reference topic. A real conversation needs an available model. Under **AI connections**, check Gemini Nano and approve a download only if supported. An approved ChatGPT build opens the system browser and uses only eligible plan permission. Hosted access requires a configured build, Google and possibly an owner invitation. Never enter provider API keys. Check the destination before sending. Try a general question, then a follow-up. For a hosted schedule proposal enable just the routine under **Use my records** and ask to simplify it. Inspect the preview, approve or dismiss it.
7. Daily data stays local even after Google sign-in. Save an encrypted backup before updates, uninstall, phone changes or switching between different test signatures. Restore from your profile and check the counts. This replaces local records. Keep the backup and its password apart. A lost password cannot be recovered. CSV files are unencrypted.
8. To leave, disconnect AI and sign out. Manage any remaining grant in the provider's own settings. A local guest profile is shared with anyone who can open it on that device. Use device lock on a personal phone. Avoid entering private records on shared or untrusted devices.

This is a tracking tool. It cannot establish medical suitability or the cause of a change. For emergencies call local emergency services.
