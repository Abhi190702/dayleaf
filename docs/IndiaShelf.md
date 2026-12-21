# Finding and tracking products in Dayleaf

Open Shelf and type the name of the product you already have. Tap **Find products in India** to carry that text into the catalogue. Try “vitamin C serum”, “azelaic acid”, “moisturiser” or “conditioner”. You can clear the text to browse, narrow by brand and set a maximum price in rupees **per pack**.

## Product details and privacy

- The built-in directory contains selected manufacturer listings. Reference prices are examples from the linked brand pages for the displayed sizes. They may have changed. They never count as money you spent. Enter your actual cost when saving. Entries without reliable prices are separate from ranked packs.
- **Load directory photos** requests the selected public thumbnails with your approval. **Search online & load photos** checks the selected brands for a public topic, variants and current offers. Enable Online lookup in Personalisation first. You can always cancel, open an individual source in your browser, or add a bottle and take your own photo.
- You see the public topic and the hosts before a search. The brand sites see the public search, product requests and standard network information such as your IP. Dayleaf filters the text you typed locally and orders results on this phone. It sends no personal history, budget, identity tokens or chat. A photo saved with a product becomes an ordinary journal photo and follows the existing encrypted export controls.
- Storefronts can limit automated requests, and the same name can cover different formulations. No store result proves an ingredient is present or safe for you. Prices, discounts, stock and delivery can vary. Verify the exact pack before purchasing. This is a partial directory for India. Other products can be entered manually.

## First bottle and refills

1. Choose **Add to Shelf**. Review the name, category, exact variant, full size and unit. For a partly used 50 ml bottle, enter 18 ml in **Remaining before logged uses** if that was the amount left when you started tracking. Set a typical amount per use, a low-stock quantity and an optional notice period of 1–28 days.
2. Set the goals you want to observe. Check the label and directions against your own package, then save. Dayleaf does not approve a label from a listing.
3. Record use in the product detail screen or complete a linked routine step. Use only one method for each use. Adjust the amount if needed. Undo an accidental event in the history. A plan, skipped step or search never consumes inventory.
4. The projection needs three separate days of measured use in the last 28 days and at least one in the last seven. It uses the recorded amount per calendar day and assumes all uses are logged. Unknown quantities, unmeasured events, old data and implausibly long projections suppress the estimate. Check the label date separately. Enable **Refill & expiry** reminders for the relevant active care area. Android may delay notifications.
5. Check **Today** or the **Refill** filter. Open a bottle for a source link, other eligible products you own and new listings. Alternatives share a category. They may serve a different purpose. Ask a clinician about replacing a prescribed product.

## Goals and feedback

Open **Care → Goals & progress**. Use the free text goal for your own wording. Choose focus areas for matching and use the plan editor to schedule steps. A custom goal still needs a concrete scheduled action. The seven-day summary counts logged steps. **Product check-in** tracks your experience for a goal once a day. A later entry for the same day and goal replaces the earlier one. A worse observation prompts a hold. Review holds separately from allergies, paused products and recorded reactions. Improvements may have several causes.

In Ask, try “When will my Cloud wash run out?”, “Which products are running low?”, “What are my goals?” or “What should I do today?”. These calculations use permitted local records, so they work without a Qwen download. General conversation and supported plan highlights still use the existing on-device assistant.

## Developer checks

Run the project checks from the repository root and the following commands in `apps/mobile`.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub test/india_shelf_test.dart
flutter test --no-pub
dart run tool/evaluate.dart
```

An optional `dart run tool/check_stores.dart` requests only the bundled public test listings. Respect service limits. A refusal or missing image is an unavailable result. No checkout or account is used. The integration uses [public product lookups](https://shopify.dev/docs/api/ajax/reference/product) and [predictive search](https://shopify.dev/docs/api/ajax/reference/predictive-search) where available. Links in the directory identify each source. Verify terms, image permissions and feed agreements before general distribution.

