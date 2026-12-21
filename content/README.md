# Local library and planner rules

See [identity sources and review limits](../knowledge/SOURCES.md).

The compiled library lives in [library.dart](../apps/mobile/lib/library.dart). Entries include wording, publisher and source links for cleanser and moisturiser use, broad spectrum sunscreen, hair and scalp care, niacinamide, labels, meal variety and urgent symptoms. Source checks dated 21 December 2026 are editorial only. Medical, dietetics, local-language and public distribution reviews are outstanding. No treatment instructions, diagnoses or causal scores are intended.

The [planner](../apps/mobile/lib/domain.dart) applies rule version 1. Times are editable scheduling estimates. They are not clinical recommendations. Inputs include priorities, selected days, time, printed labels, user-confirmed directions, exclusions, stock, date limits, cost and recent discomfort. Automatic choices require a reviewed label and an explicit direction check. Only a small alias set is covered. Uncertainty still requires review. Pausing an item prevents promotion. A generic suggestion invites review and does not require buying something. A custom schedule should never replace instructions from a qualified professional.

Meal ideas are original approximate per-serving ingredient lists. The matching logic handles explicit exclusions and a short list of aliases. It cannot guarantee the absence of allergens, trace contamination or adequate nutrition. The user must check each recipe. No third-party nutrition database or live price catalogue is bundled.
