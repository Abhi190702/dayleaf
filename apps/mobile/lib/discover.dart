part of 'main.dart';

extension _Discover on _App {
  Widget bottleIcon(RowData item) {
    if (item['photo'] != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          base64Decode(item['photo']),
          width: 48,
          height: 54,
          cacheWidth: 144,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(Icons.inventory_2_outlined),
        ),
      );
    }
    return const Icon(Icons.inventory_2_outlined);
  }

  Future<void> discover({
    String initial = '',
    String? category,
    String? priceLimit,
  }) async {
    final owner = uid, target = j;
    final local = <String, dynamic>{
      if (initial.trim().isNotEmpty) 'filter': initial,
      'topic': topicFor(initial.isEmpty ? category ?? '' : initial),
      'brand':
          indiaStores.entries
              .where((e) => searchable(initial).contains(searchable(e.value)))
              .firstOrNull
              ?.key ??
          'all',
      if (currency == 'INR' && (priceLimit ?? p['budget']) != null)
        'price': (priceLimit ?? p['budget']).toString(),
    };
    final results = <Listing>[];
    final images = <Uri, Uint8List>{};
    final client = IndiaLookup();
    bool alive = true, working = false;
    String? report;
    int attempts = 0;
    bool valid() => mounted && alive && !locked && target == j0 && owner == uid;
    bool online() => valid() && controls['online'] == true;
    Future<void> check(VoidCallback update, {Listing? single}) async {
      if (working || !valid()) return;
      if (!online()) {
        await personalisation();
        if (!online()) return;
      }
      final term = local['topic'] as String;
      final hosts = single != null
          ? [single.host]
          : local['brand'] == 'all'
          ? indiaStores.keys.toList()
          : [local['brand'] as String];
      final confirmed = await confirm(
        'Load brand listings?',
        '${single == null ? "Public term · $term" : "Product · ${single.name}"}\n\n${hosts.join(", ")} and cdn.shopify.com\n\nCheck public listings, storefront currency and photos. Sites see this interest, your IP and connection details. Your search box, budget and journal stay here. Results vary by store.',
        yes: 'Check once',
      );
      if (!confirmed || !online() || working) return;
      final ticket = ++attempts;
      bool allowed() => online() && attempts == ticket;
      working = true;
      results.clear();
      report = 'Checking ${hosts.length} stores…';
      update();
      int unavailable = 0;
      try {
        // Bound simultaneous shops and image downloads on mobile.
        for (var i = 0; i < hosts.length && allowed(); i += 2) {
          await Future.wait(
            hosts.skip(i).take(2).map((host) async {
              try {
                final rows = await client.search(
                  host,
                  term,
                  exact: single?.handle,
                );
                if (!allowed()) return;
                results.addAll(rows);
                update();
                final photos = <Uri>{};
                for (final item in rows) {
                  if (!allowed()) return;
                  final photo = item.image;
                  if (photo == null ||
                      !photos.add(photo) ||
                      photos.length > 5) {
                    continue;
                  }
                  try {
                    final bytes = await client.picture(item);
                    if (!allowed()) return;
                    images[photo] = bytes;
                    update();
                  } catch (_) {
                    /* The product remains editable without a photo. */
                  }
                }
              } catch (_) {
                unavailable++;
              }
            }),
          );
        }
      } finally {
        if (allowed()) {
          working = false;
          report =
              '${results.length} pack options returned · $unavailable stores unavailable. Verify size and price before buying.';
          update();
        }
      }
    }

    Future<void> loadPhotos(List<Listing> cards, VoidCallback update) async {
      if (working || !valid()) return;
      if (!online()) await personalisation();
      if (!online()) return;
      final selected = cards
          .where((x) => x.image != null && !images.containsKey(x.image))
          .toList();
      if (selected.isEmpty) return;
      final hosts = selected.map((e) => e.image!.host).toSet();
      if (!await confirm(
        'Load ${selected.length} directory photos?',
        '${hosts.join(", ")}\n\nRequest only the public images for ${selected.map((e) => e.name).join(", ")}. These sites see your IP and which images you request. Your journal stays here.',
        yes: 'Load photos',
      )) {
        return;
      }
      if (!online() || working) return;
      working = true;
      int count = 0;
      update();
      for (final item in selected) {
        if (!online()) return;
        try {
          final picture = await client.picture(item);
          if (!online()) return;
          images[item.image!] = picture;
          count++;
          update();
        } catch (_) {
          /* The user can supply a private photo instead. */
        }
      }
      if (!valid()) return;
      report =
          'Loaded $count of ${selected.length} photos. You can also add your own.';
      working = false;
      update();
    }

    try {
      await page('Find products in India', (update) {
        if (!valid()) {
          return [caption('Reopen search for the current profile.')];
        }
        final filter = local['filter'] as String? ?? '';
        final cap = minorUnits(local['price']?.toString());
        final host = local['brand'];
        final badCap = local['price'] != null && cap == null;
        final picks = results
            .where(
              (x) => x.matches(filter) && (host == 'all' || x.host == host),
            )
            .toList();
        final shown = badCap
            ? <Listing>[]
            : picks
                  .where(
                    (x) => cap == null || x.paise != null && x.paise! <= cap,
                  )
                  .toList();
        final known = indiaIndex
            .where(
              (x) =>
                  x.matches(filter) &&
                  (host == 'all' || x.host == host) &&
                  !results.any((y) => x.host == y.host && x.handle == y.handle),
            )
            .toList();
        final showGoals = j.careFocus;
        final references = known
            .where(
              (e) =>
                  !badCap &&
                  e.paise != null &&
                  (cap == null || e.paise! <= cap),
            )
            .toList();
        final unknown = known.where((e) => e.paise == null).toList();
        final excluded = j.products
            .where(
              (r) =>
                  r['careHold'] == true ||
                  r['hold'] != null ||
                  r['reaction'] != null ||
                  r['state'] == 'Avoid',
            )
            .toList();
        bool hidden(Listing x) => excluded.any(
          (r) =>
              listingLink(r['source'])?.path == x.link.path &&
                  listingLink(r['source'])?.host == x.host ||
              searchable('${r["brand"] ?? ""} ${r["name"]}') ==
                  searchable('${x.brand} ${x.name}'),
        );
        int rank(Listing x) =>
            (x.available == false || hidden(x) ? -100 : 0) +
            (x.role == category ? 10 : 0) +
            showGoals.where((g) => goalRoles[g]!.contains(x.role)).length;
        references.sort((a, b) {
          final c = rank(b).compareTo(rank(a));
          return c != 0 ? c : a.paise!.compareTo(b.paise!);
        });
        shown.sort((a, b) {
          final c = rank(b).compareTo(rank(a));
          return c != 0
              ? c
              : (a.paise ?? 100000000).compareTo(b.paise ?? 100000000);
        });
        Widget row(Listing item) {
          final bytes = images[item.image];
          final amount = item.paise == null
              ? 'Price unknown'
              : '₹${fmt(item.paise! / 100)}';
          final current = item.checked != null;
          final same = j.products
              .where((v) => v['source'] == item.link.toString())
              .firstOrNull;
          final matches = showGoals.where(
            (g) => goalRoles[g]!.contains(item.role),
          );
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: panel([
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: ColoredBox(
                      color: colors.surfaceContainerLow,
                      child: SizedBox(
                        width: 78,
                        height: 96,
                        child: bytes == null
                            ? const Icon(Icons.photo_outlined)
                            : Image.memory(
                                bytes,
                                fit: BoxFit.contain,
                                cacheWidth: 240,
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.hide_image_outlined),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        caption(item.brand),
                        Text(item.name, style: t.textTheme.titleMedium),
                        if (item.variant.isNotEmpty) caption(item.variant),
                        Text(amount, style: t.textTheme.titleMedium),
                      ],
                    ),
                  ),
                ],
              ),
              small,
              if (current)
                caption(
                  'Checked ${day(item.checked!)} · ${item.available == false
                      ? "Sold out"
                      : item.available == true
                      ? "Listed in stock"
                      : "Stock unknown"}',
                )
              else
                caption(
                  item.paise == null
                      ? 'Pack or price unverified · check the exact listing'
                      : 'Reference price · $referenceDate · check current offer',
                ),
              if (hidden(item))
                Text(
                  'Review your previous avoidance or reaction.',
                  style: TextStyle(color: colors.error),
                )
              else if (matches.isNotEmpty)
                caption(
                  'Category for ${matches.join(", ")} · verify the exact formula',
                ),
              if (same != null) caption('Already on Shelf · ${same["state"]}'),
              if (!current)
                button(
                  'Check packs & photo',
                  () => check(update, single: item),
                  secondary: true,
                ),
              button('Add to Shelf', () async {
                if (!valid()) return;
                if (same != null &&
                    !await confirm(
                      'Another bottle?',
                      'This listing is already on your shelf. Each bottle has separate stock.',
                      yes: 'Add another',
                    )) {
                  return;
                }
                if (!valid()) return;
                final draft = item.draft(inr: currency == 'INR');
                if (bytes != null) draft['photo'] = base64Encode(bytes);
                await productForm(listing: draft);
                if (valid()) update();
              }),
              TextButton.icon(
                onPressed: () => openSource(item.link),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('View on brand site'),
              ),
            ]),
          );
        }

        return [
          caption(
            'Filter by name, brand or type. Online checks use the public topic below.',
          ),
          field(
            local,
            'filter',
            'Search products',
            hint: 'Vitamin C, azelaic acid, conditioner…',
            changed: () {
              if (!working) local['topic'] = topicFor(local['filter'] ?? '');
              update();
            },
          ),
          gap,
          DropdownButtonFormField<String>(
            key: ValueKey(local['topic']),
            initialValue: local['topic'],
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Public search topic'),
            items: [
              for (final t in catalogTopics)
                DropdownMenuItem(value: t, child: Text(t)),
            ],
            onChanged: working
                ? null
                : (v) {
                    local['topic'] = v;
                    update();
                  },
          ),
          gap,
          DropdownButtonFormField<String>(
            initialValue: host,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Brand'),
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('All supported brands'),
              ),
              for (final k in indiaStores.entries)
                DropdownMenuItem(value: k.key, child: Text(k.value)),
            ],
            onChanged: working
                ? null
                : (v) {
                    local['brand'] = v;
                    update();
                  },
          ),
          field(
            local,
            'price',
            'Maximum per pack (₹)',
            type: const TextInputType.numberWithOptions(decimal: true),
            changed: update,
          ),
          if (badCap)
            caption('Enter a rupee amount with at most two decimal places.'),
          if (working) ...[
            gap,
            const LinearProgressIndicator(),
            button('Stop search', back, secondary: true),
          ] else
            button('Search online & load photos', () => check(update)),
          if (!working &&
              [
                ...references,
                ...unknown,
              ].any((e) => e.image != null && !images.containsKey(e.image)))
            button(
              'Load directory photos',
              () => loadPhotos([...references, ...unknown], update),
              secondary: true,
            ),
          if (report != null) caption(report!),
          if (picks.length > shown.length)
            caption(
              '${picks.length - shown.length} excluded by budget or unknown price.',
            ),
          if (results.isNotEmpty && picks.isEmpty)
            caption(
              'No matches for your local filter. Clear it to see the returned packs.',
            ),
          if (shown.isNotEmpty) ...[
            heading('Brand results'),
            caption(
              'Relevant categories first, then lower price. Check label, allergies and directions before use.',
            ),
            ...shown.map(row),
          ],
          if (references.isNotEmpty) ...[
            heading('Reference packs'),
            caption(
              'Brand pages checked $referenceDate. Verify today’s price, size, stock and ingredients before buying.',
            ),
            ...references.map(row),
          ],
          if (known.length > references.length + unknown.length)
            caption('Some reference packs exceed the price limit.'),
          if (unknown.isNotEmpty) ...[
            heading('Product directory'),
            caption('Prices unknown · excluded from budget ranking'),
            ...unknown.map(row),
          ],
          button(
            'Enter a product manually',
            () => productForm(
              initialRole: category,
              listing: {if (filter.isNotEmpty) 'name': filter},
            ),
            secondary: true,
          ),
        ];
      });
    } finally {
      alive = false;
      client.close();
      images.clear();
    }
  }
}
