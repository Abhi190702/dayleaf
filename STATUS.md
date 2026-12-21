# Dayleaf build record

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
