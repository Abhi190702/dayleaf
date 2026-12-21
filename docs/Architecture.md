# How Dayleaf handles your data

## Data boundaries

| Operation | Leaves the phone | Local handling |
| --- | --- | --- |
| Guest start, journal, ordinary Ask and Qwen inference | No Dayleaf server request | Profile, records, photos, chats and confirmed preferences in the current encrypted vault |
| Google sign-in on configured builds | Account credentials and identity tokens handled by Google and Firebase Auth, ordinary SDK connection metadata | Firebase UID selects the local profile. No journal upload or remote generation |
| Qwen download | Fixed public model URL, range requests, network metadata to Hugging Face and its file delivery hosts | Fixed revision, byte count and SHA-256 checked before promotion. No journal data in requests |
| Check online once | Exact reviewed public topic and fixed service parameters, identifying app user agent, IP and ordinary HTTPS metadata to NLM or English Wikipedia | The last result is transient. Local fit uses a separate permission. The network layer receives no free-form question, token, profile, photo or conversation |
| Open a source | Confirmed link goes to the system browser, where browser cookies and history may apply | Separate from search approval |
| Backup, CSV, copy, import or photo selection | User-chosen files, external picker or clipboard may be seen by other apps or sync services | Only explicit journal sections enter a password-protected backup. CSV has three columns. Keep copies and passwords private |

Android data extraction and backup rules exclude private app storage. Device-vendor transfer behaviour is unverified. No analytics or hosted generation service is configured. Android input methods, privileged software, OS diagnostics and a compromised or unlocked device are outside the app's privacy boundary.

## Ownership and lifecycle

[Vault](../apps/mobile/lib/vault.dart) encrypts authenticated profile snapshots using AES-256-GCM under a per-profile key in platform secure storage. SQLite stores owner identifiers, ordered parts and ciphertext. Writes are serialized and replace the profile in one transaction. Missing keys, invalid formats and owner mismatches fail closed. Portable backups have a separate password-derived key. A restore starts without memory or chat and resets reminders.

[Memory](../apps/mobile/lib/memory.dart) stores individually confirmed facts, scope, source, revision, timestamps, expiry and status. Imported legacy free text stays inactive for review. Retired conversations remain locally readable. Previously stored gateway settings and obsolete plan credentials are retired on migration. No older transcript is mined for preferences. A new chat invalidates live history, permissions and previews. Lock, sign-out, permission changes and deletion invalidate in-flight work. The current chat can keep a visible copy of an earlier answer until the chat is deleted. Free-form notes are for recall. They cannot become plan instructions.

[Ask](../apps/mobile/lib/ask.dart) routes urgent wording, explicit controls, live-data limitations and checked calculations before generation. Record groups need consent. Earlier tool turns may resolve named products and pronouns locally. Only recent general turns go to open conversation. Plans provide a small bounded packet of derived facts, never raw journal notes or photos. Qwen may select up to three known references. Parsing, uniqueness, packet membership and current-record checks gate display. A failed selection leaves a checked preview. Explicit user approval is required for changes. General replies are unverified.

[Online lookup](../apps/mobile/lib/lookup.dart) accepts a single allowlisted term for two minutes, once per approval. The transport rejects HTTP redirects, unexpected formats, oversized responses and unexpected topics. It strips markup and rejects suspicious instruction text. Results never enter the model instruction channel. Search has a two-second interval and a 16-second deadline. There is no general-purpose browser, live commerce API or background search. [MedlinePlus](https://medlineplus.gov/about/developers/webservices/) and [MediaWiki](https://www.mediawiki.org/wiki/API:Search) can be unavailable or rate limited.

## What onboarding changes

| Inputs | Effect |
| --- | --- |
| Modules, custom category, priorities, routine days and period minutes | Visible areas, plan ordering, eligible dates and available time |
| Skin concerns | Dryness changes the routine proposal. Other concern tags and skin feel are descriptive |
| Hair wash days | Scheduled wash and conditioning dates |
| Reviewed labels, actual usage, dates, stock, product state, confirmation of directions, reactions, known contact allergies and avoid list | Eligibility before ranking. Missing or uncertain evidence can exclude a product |
| Texture, experience, Keep, opened date, existing plan, budget per bottle and currency | Explainable ordering, continuity, display and price ceiling. Purchase totals are evaluated separately |
| Diet, food allergies, exclusions and cooking time | Filter meal choices by explicit names, a limited alias list and preparation time |
| Habit name and water target | Habit step and journal goal |
| Name, goal, routine notes, skin notes, hair pattern, thickness, density, porosity, scalp, hair concerns and goals, body area, body concerns and notes | Display and reference. No inferred medical diagnosis or automatic ingredient suitability |
| Cuisine, weekly food budget, bedtime, activity preference, reaction notes, region, preferred units and other notes | Personal records. No automatic food-cost verification, inferred allergy, conversion or regional product claim |

Progress counts observed check-ins and missing days separately. Feedback can change ranking or place a product on hold. Repeated time pressure can offer a preview. No causal conclusions are inferred. Local memory has no cross-device sync, background training, hidden embedding service or irreversible automatic profile updates.
