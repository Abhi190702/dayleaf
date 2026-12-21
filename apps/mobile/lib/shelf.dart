part of 'main.dart';

extension _Shelf on _App {
  List<Widget> dateFields(
    RowData v,
    List<String> keys,
    List<String> titles,
    VoidCallback refresh,
  ) => [
    for (final (i, k) in keys.indexed)
      tile(
        titles[i],
        v[k] ?? 'Unknown',
        Icons.calendar_today_outlined,
        () async {
          final value = await showDatePicker(
            context: nav.currentContext!,
            initialDate: DateTime.tryParse(v[k] ?? '') ?? j.now(),
            firstDate: DateTime(1900),
            lastDate: DateTime(2150),
          );
          if (value != null) {
            v[k] = day(value);
            refresh();
          }
        },
        trailing: v[k] == null
            ? null
            : iconBtn('Clear date', Icons.close, () {
                v.remove(k);
                refresh();
              }),
      ),
  ];
  String stock(RowData r) =>
      j.left(r) == null ? 'Count only' : '${fmt(j.left(r))} ${r["unit"]} left';
  Widget productTile(RowData r) => tile(
    titleOf(r),
    '${r["role"]} · ${stock(r)}\n${j.blocked(r, j.today) ?? "Reviewed label · follow directions"}',
    j.blocked(r, j.today) == null
        ? Icons.inventory_2_outlined
        : Icons.info_outline,
    () => productDetail(r),
    leading: bottleIcon(r),
  );
  Future<XFile?> photo() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: nav.currentContext!,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in ImageSource.values)
              tile(
                s.name == 'camera' ? 'Take a photo' : 'Choose a photo',
                '',
                s.name == 'camera'
                    ? Icons.camera_alt_outlined
                    : Icons.photo_outlined,
                () => Navigator.pop(c, s),
              ),
          ],
        ),
      ),
    );
    if (source == null) return null;
    try {
      return await ImagePicker().pickImage(
        source: source,
        maxWidth: 1400,
        maxHeight: 1600,
        imageQuality: 78,
      );
    } catch (_) {
      toast('Image unavailable. Check permission or enter text.');
      return null;
    }
  }

  Widget photoPicker(RowData v, VoidCallback refresh) => Column(
    children: [
      if (v['photo'] != null) ...[
        gap,
        Image.memory(
          base64Decode(v['photo']),
          height: 180,
          errorBuilder: (_, _, _) => const Icon(Icons.hide_image),
        ),
        TextButton(
          onPressed: () {
            v.remove('photo');
            refresh();
          },
          child: const Text('Remove photo'),
        ),
      ],
      tile(
        'Add a private photo',
        'Stored with your encrypted records',
        Icons.add_a_photo_outlined,
        () async {
          final file = await photo();
          if (file != null) {
            v['photo'] = base64Encode(await file.readAsBytes());
            refresh();
          }
        },
      ),
    ],
  );
  Future<String?> scan(String mode) async {
    final f = await photo();
    if (f == null) return null;
    try {
      final value = await device.invokeMethod<String>(mode, f.path);
      if (value != null && value.trim().isNotEmpty) return value;
    } catch (_) {}
    toast('No clear result. Try a closer photo or type it in.');
    return null;
  }

  Future<void> productForm({
    RowData? original,
    RowData? listing,
    String? barcode,
    bool repeat = false,
    bool wishlist = false,
    String? initialRole,
  }) async {
    final v = original == null
        ? <String, dynamic>{
            'id': id(),
            'state': wishlist ? 'Wish list' : 'Owned',
            'role': ?initialRole,
            'unit': 'ml',
            'barcode': barcode,
            'slot': 'Morning',
            ...?listing,
          }
        : copy(original);
    if (repeat) {
      for (final k in [
        'initial',
        'opened',
        'expiry',
        'bought',
        'feedback',
        'experience',
        'outcomeLog',
        'refill',
        'photo',
        'reviewed',
        'cleared',
        'reaction',
        'careHold',
        'hold',
      ]) {
        v.remove(k);
      }
      v['id'] = id();
      v['state'] = 'Owned';
      v['definition'] = original?['definition'] ?? original?['id'];
    }
    v['definition'] ??= v['id'];
    String? error;
    await page(
      repeat
          ? 'New bottle'
          : original == null
          ? 'Add product'
          : 'Edit product',
      (update) => [
        if (listing != null) ...[
          if (v['photo'] != null)
            Image.memory(
              base64Decode(v['photo']),
              height: 145,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          caption(
            'Confirm this pack, category, price paid and quantity. The listing cannot verify the label or directions.',
          ),
        ] else
          caption('Only name and category are required.'),
        field(v, 'name', 'Product name'),
        options(v, 'role', 'Category', roles, update),
        options(v, 'state', 'Status', [
          'Owned',
          'Wish list',
          'Paused',
          'Finished',
          'Archived',
          'Avoid',
        ], update),
        if (error != null) Text(error!, style: TextStyle(color: colors.error)),
        heading('Bottle details'),
        field(v, 'brand', 'Brand'),
        field(v, 'variant', 'Variant'),
        options(v, 'texture', 'Texture you noticed', textures, update),
        SwitchListTile(
          value: v['differentFormula'] == true,
          title: const Text('Label belongs to a different formulation'),
          onChanged: (b) {
            v['differentFormula'] = b;
            update();
          },
        ),
        if (v['state'] == 'Wish list') ...[
          field(v, 'market', 'Country or region'),
          field(v, 'priced', 'Price checked · YYYY-MM-DD'),
        ],
        options(
          v,
          'benefits',
          'What are you tracking with this bottle?',
          goalTags,
          update,
          multi: true,
        ),
        options(v, 'unit', 'Unit', ['ml', 'g', 'pieces'], update),
        for (final (k, label) in [
          ('size', 'Full size'),
          ('initial', 'Remaining before logged uses'),
          ('dose', 'Amount per use'),
          ('cost', 'Price ($currency)'),
          ('low', 'Low stock threshold'),
          ('lead', 'Refill notice · days ahead (default 7)'),
        ])
          field(
            v,
            k,
            label,
            type: const TextInputType.numberWithOptions(decimal: true),
          ),
        ...dateFields(
          v,
          ['bought', 'opened', 'expiry'],
          ['Purchase date', 'Opened on', 'Printed expiry'],
          update,
        ),
        field(v, 'months', 'Months after opening', type: TextInputType.number),
        field(v, 'barcode', 'Barcode'),
        heading('Label & directions'),
        button('Scan label on device', () async {
          final result = await scan('label');
          if (result == null) return;
          if (await confirm('Review extracted text', result, yes: 'Use text')) {
            v['label'] = result;
            v['reviewed'] = false;
            v['scan'] = id();
            update();
          }
        }, secondary: true),
        KeyedSubtree(
          key: ValueKey(v['scan']),
          child: field(
            v,
            'label',
            'Ingredients as printed',
            lines: 4,
            changed: () {
              if (v['reviewed'] == true) {
                v['reviewed'] = false;
                update();
              }
            },
          ),
        ),
        CheckboxListTile(
          title: const Text('I checked the complete label'),
          value: v['reviewed'] == true,
          onChanged: (x) {
            v['reviewed'] = x;
            update();
          },
        ),
        field(v, 'source', 'Source or listing'),
        field(v, 'directions', 'Directions', lines: 2),
        field(v, 'warnings', 'Warnings'),
        options(v, 'slot', 'When to use', periods, update),
        CheckboxListTile(
          title: const Text('Directions allow this step on my scheduled days'),
          value: v['cleared'] == true,
          onChanged: (x) {
            v['cleared'] = x;
            update();
          },
        ),
        field(v, 'notes', 'Notes', lines: 2),
        photoPicker(v, update),
        button('Save product', () async {
          error = null;
          if (v['name'] == null ||
              v['role'] == null ||
              v['unit'] == null ||
              v['state'] == null) {
            error = 'Enter a name and choose category, unit and status.';
          }
          for (final k in [
            'size',
            'initial',
            'dose',
            'cost',
            'low',
            'months',
          ]) {
            if (v[k] != null &&
                (number(v[k]) == null ||
                    number(v[k])! < 0 ||
                    (['size', 'dose', 'months'].contains(k) &&
                        number(v[k]) == 0))) {
              error = 'Check the value for $k.';
            }
          }
          if (v['lead'] != null &&
              !List.generate(28, (i) => '${i + 1}').contains(v['lead'])) {
            error = 'Choose 1 to 28 whole days for refill notice.';
          }
          if (v['months'] != null &&
              (int.tryParse(v['months']) ?? 9999) > 240) {
            error = 'Check the opening period.';
          }
          if ((number(v['initial']) ?? 0) >
              (number(v['size']) ?? double.infinity)) {
            error = 'Remaining is larger than full size.';
          }
          if ((v['label'] ?? '').isEmpty) v['reviewed'] = false;
          if (j.uses(v['id']).isNotEmpty && v['unit'] != original?['unit']) {
            error = 'Keep the original unit for logged uses.';
          }
          if (error != null) {
            update();
            toast(error!);
            return;
          }
          if (v['priced'] != null) {
            final stamp = DateTime.tryParse(v['priced']);
            if (stamp == null ||
                day(stamp) != v['priced'] ||
                stamp.isAfter(j.now())) {
              toast('Check the price date.');
              return;
            }
          }
          v['updated'] = j.today;
          v['created'] ??= j.today;
          final list = data['products'] as List;
          if (original != null && !repeat) {
            list[list.indexOf(original)] = v;
          } else {
            list.add(v);
          }
          await save();
          alarms();
          back();
          if (data['ready'] == true) toast('Saved to Shelf');
        }),
      ],
    );
  }

  void productDetail(RowData initial) {
    page(titleOf(initial), (_) {
      final r = j.product(initial['id']);
      if (r == null) return [];
      final uses = j.uses(r['id']);
      final cost = unitPrice(r), dose = number(r['dose']);

      final issue = j.blocked(r, j.today);
      return [
        if (r['photo'] != null)
          Image.memory(
            base64Decode(r['photo']),
            height: 185,
            errorBuilder: (_, _, _) => const Icon(Icons.hide_image),
          ),
        Text('${r["role"]} · ${r["state"]}', style: t.textTheme.titleLarge),
        panel([
          Text(stock(r), style: t.textTheme.titleLarge),
          small,
          caption(
            '${uses.length} uses · last ${uses.lastOrNull?["date"] ?? "—"}',
          ),
          if (dose != null && cost != null)
            caption('$currency ${fmt(cost * dose)} per standard use'),
          caption(j.bottleStatus(r)),
          caption(
            'Estimates assume you log every use. Enable Refill & expiry in reminders for alerts.',
          ),
        ], tinted: true),
        gap,
        Text(
          issue ?? 'Reviewed label. Check your own tolerance and instructions.',
        ),
        caption(
          'Printed expiry · ${r["expiry"] ?? "Unknown"}\nAfter opening · ${pao(r) ?? "Unknown"}\nEarlier limit · ${limit(r) ?? "Unknown"}',
        ),
        heading('Ingredients'),
        SelectableText(r['label'] ?? 'Label unknown'),
        caption('${r["source"] ?? "User entry"} · ${r["updated"]}'),
        for (final k in [
          'directions',
          'warnings',
          'notes',
          'reaction',
          'feedback',
        ])
          if (r[k] != null) Text('$k · ${r[k]}'),
        if (r['state'] == 'Owned') ...[
          button('Record use', () async {
            if (issue != null &&
                !await confirm(
                  'Record a past use?',
                  '$issue. Log only a use that already happened. This does not recommend using it again.',
                  yes: 'Log use',
                )) {
              return;
            }
            num? amount;
            if (dose != null) {
              amount = number(
                await askText('Amount in ${r["unit"]}', initial: fmt(dose)),
              );
              if (amount == null) return;
            }
            markManual(r, amount);
          }),
          button('Flag reaction & pause', () async {
            final note = await askText('What did you notice?');
            if (note == null) return;
            if (urgent(note)) {
              await confirm('Get urgent help', library.last.$2, yes: 'Close');
            }
            r['state'] = 'Paused';
            r['reaction'] = '${j.today} · $note';
            data['logs'].add({
              'id': id(),
              'date': j.today,
              'dept': roleDept(r['role']),
              'notes': note,
              'item': r['id'],
              'comfort': 'Uncomfortable',
            });
            save();
          }, secondary: true),
        ],
        button('Edit product', () => productForm(original: r), secondary: true),
        button(
          'Repurchase',
          () => productForm(original: r, repeat: true),
          secondary: true,
        ),
        button(
          'Ask about this product',
          () => openAsk('How should I compare ${titleOf(r)} with what I own?'),
          secondary: true,
        ),
        for (final label in [
          'Does this fit?',
          'Compare with mine',
          'Use in a routine',
        ])
          tile(
            label,
            titleOf(r),
            Icons.chat_bubble_outline,
            () => openAsk('$label ${titleOf(r)}'),
          ),
        for (int n = 0; n < 7; n++)
          if (j
              .scheduled(day(offset(j.now(), n)))
              .any((s) => s['item'] == r['id']))
            caption(
              'Planned · ${day(offset(j.now(), n))} · Stock unchanged until used.',
            ),
        ...replacementWidgets(r),
        heading('Your experience'),
        outcomeButtons(r),
        for (final reason in j.reasons(r)) caption(reason),
        Wrap(
          spacing: 8,
          children: [
            for (final name in [
              'Keep',
              'Paused',
              'Finished',
              'Archived',
              'Avoid',
              'Refill',
            ])
              ActionChip(
                label: Text(name),
                onPressed: () {
                  if (name == 'Keep') {
                    r['feedback'] = name;
                  } else if (name == 'Refill') {
                    r['refill'] = r['refill'] != true;
                  } else {
                    r['state'] = name;
                  }
                  r['updated'] = j.today;
                  save();
                  alarms();
                },
              ),
          ],
        ),
        for (final e in uses.reversed)
          tile(
            e['date'],
            '${fmt(number(e["dose"]))} ${r["unit"]} · ${e["snapshot"]["name"]}',
            Icons.history,
            () async {
              if (await confirm(
                'Undo this use?',
                'The amount will return to this bottle.',
              )) {
                unmark('${e["date"]}/${e["step"]}');
              }
            },
          ),
        button('Delete product', () async {
          if (await confirm(
            'Delete ${titleOf(r)}?',
            'Removes this bottle and its usage. Routine snapshots and separate notes remain. Review linked steps.',
            yes: 'Delete',
          )) {
            data['products'].remove(r);
            j.events.removeWhere((k, e) => e['item'] == r['id']);
            back();
            save();
          }
        }, secondary: true),
      ];
    });
  }

  void markManual(RowData r, num? amount) {
    try {
      j.record(
        {
          'name': titleOf(r),
          'id': id(),
          'item': r['id'],
          'dept': roleDept(r['role']),
        },
        j.today,
        'Done',
        amount: amount,
        manual: true,
      );
      save();
      alarms();
    } on StateError catch (e) {
      toast(e.message);
    }
  }

  void comparePair(List<RowData> bottles, String? ingredient, num? budget) {
    final a = bottles.first, b = bottles.last;
    final complete = bottles.every(
      (r) => r['reviewed'] == true && tokens(r['label'] ?? '').isNotEmpty,
    );
    final common = tokens(
      a['label'] ?? '',
    ).intersection(tokens(b['label'] ?? ''));
    page(
      'Compare two products',
      (_) => [
        panel([
          Text(comparePrice(a, b), style: t.textTheme.titleLarge),
          small,
          caption(
            complete
                ? (common.isEmpty
                      ? 'No shared names found on the reviewed labels.'
                      : 'Shared names · ${common.map((s) => s == 'aqua' ? 'water' : s).join(", ")}')
                : 'A label is incomplete. Shared ingredients are unknown.',
          ),
          caption(
            'Only printed names and saved aliases are compared. Prices come from your records.',
          ),
        ], tinted: true),
        button(
          'Compare with mine',
          () => openAsk('Compare my products ${titleOf(a)} and ${titleOf(b)}'),
          secondary: true,
        ),
        for (final r in bottles)
          panel([
            Text(titleOf(r), style: t.textTheme.titleLarge),
            small,
            Text('${r["role"]} · ${r["state"]} · ${stock(r)}'),
            caption(
              '${r["cost"] == null ? "Price unknown" : "$currency ${r["cost"]}"} · ${fmt(unitPrice(r))} / ${r["unit"]}',
            ),
            if (ingredient != null)
              Text('$ingredient · ${labelStatus(r, ingredient)}'),
            if (complete)
              caption(
                'Only here · ${tokens(r["label"]).difference(common).join(", ").isEmpty ? "None" : tokens(r["label"]).difference(common).join(", ")}',
              ),
            caption(
              j.fitIssue(r, from, budget: budget, ingredient: ingredient) ??
                  'Reviewed · check current packaging before use',
            ),
            caption(
              '${j.uses(r["id"]).length} logged uses · ${r["feedback"] ?? r["reaction"] ?? "No feedback"}',
            ),
            if (r['warnings'] != null) caption(r['warnings']),
            caption('${r["source"] ?? "User entry"} · saved ${r["updated"]}'),
          ]),
      ],
    );
  }

  void compare() {
    final v = <String, dynamic>{'budget': p['budget']};
    final ids = <String>{};
    page('Find a fit', (update) {
      final start = from;
      final String? role = v['role'], ingredient = v['search'];
      final cap = number(v['budget']);
      final invalid = v['budget'] != null && (cap == null || cap < 0);
      final matches = invalid
          ? <RowData>[]
          : j.rankOwned(start, role: role, ingredient: ingredient, budget: cap);
      final top = matches.take(3).toList();
      final candidates = j.products
          .where((r) => role == null || r['role'] == role)
          .toList();
      final pair = j.products.where((r) => ids.contains(r['id'])).toList();
      String price(RowData r) =>
          r['cost'] == null ? 'Price unknown' : '$currency ${r["cost"]}';
      String overlap(RowData r) {
        final names = j
            .plan(start)
            .where(
              (s) =>
                  s['paused'] != true &&
                  (s['item'] == r['id'] ||
                      (s['item'] != null &&
                          j.product(s['item'])?['role'] == r['role']) ||
                      norm(s['name']).contains(norm(r['role']))),
            )
            .map((s) => '${s["name"]} · ${s["slot"]}');
        return names.isEmpty
            ? 'No matching linked step found.'
            : 'Check for overlap with ${names.join(", ")}.';
      }

      return [
        caption(
          'Start with your shelf. Compare saved prices and labels without sending any records.',
        ),
        options(v, 'role', 'Category', roles, update),
        field(
          v,
          'budget',
          'Budget ($currency)',
          type: const TextInputType.numberWithOptions(decimal: true),
          changed: update,
        ),
        field(v, 'search', 'Ingredient', changed: update),
        heading('Use what I own'),
        if (invalid)
          caption('Enter a budget of zero or more, or leave it blank.')
        else if (top.isEmpty)
          caption(
            'No confirmed match. You can skip this step. Look for ${role == null ? "the category you need" : "a ${role.toLowerCase()}"} with a complete label, suitable directions and a price you can check.',
          )
        else ...[
          caption(
            'You may already have what you need. Preferences and experience come first after exclusions, then routine, opened stock and saved price.',
          ),
          for (final r in top)
            panel([
              Text(titleOf(r), style: t.textTheme.titleLarge),
              small,
              Text(
                '${r["role"]} · ${price(r)} · ${fmt(unitPrice(r))} / ${r["unit"]}',
              ),
              caption(
                [
                  'Owned',
                  stock(r),
                  if (r['feedback'] == 'Keep') 'Marked Keep',
                  if (r['opened'] != null) 'Already open',
                  if (ingredient != null) '$ingredient listed',
                  if (cap != null) 'Within budget',
                  if (limit(r) == null)
                    'Expiry unknown'
                  else
                    'Date limit ${limit(r)}',
                ].join(' · '),
              ),
              caption('${r["source"] ?? "User entry"} · saved ${r["updated"]}'),
              small,
              caption(
                '${overlap(r)} Review from $start and track comfort afterwards.',
              ),
              if (j.enabled.contains(roleDept(r['role'])))
                button('Preview in my routine', () async {
                  final w = j.plan(start).map(copy).toList(), base = j.revision;
                  final n = w.length;
                  await stepEditor(
                    w,
                    null,
                    start,
                    name: r['role'],
                    item: r['id'],
                    area: roleDept(r['role']),
                  );
                  if (w.length > n) {
                    await preview(w, starts: start, revision: base);
                  }
                }, secondary: true)
              else
                caption(
                  'Enable ${roleDept(r["role"])} first to preview a routine.',
                ),
            ], tinted: r == top.first),
        ],
        button(
          'Save for later',
          () => productForm(wishlist: true, initialRole: role),
          secondary: true,
        ),
        heading('Compare your labels'),
        caption(
          'Select any two products, including wish-list items. Only eligible owned bottles can enter a routine.',
        ),
        for (final r in candidates)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: ids.contains(r['id']),
            title: Text(titleOf(r)),
            subtitle: Text(
              {
                price(r),
                if (ingredient != null) labelStatus(r, ingredient),
                if (invalid)
                  'Check budget'
                else
                  j.fitIssue(r, start, ingredient: ingredient, budget: cap) ??
                      'Reviewed · ${r["role"]}',
              }.join(' · '),
            ),
            secondary: iconBtn(
              'Details for ${titleOf(r)}',
              Icons.info_outline,
              () => productDetail(r),
            ),
            onChanged: (yes) {
              if (yes == true && pair.length >= 2) {
                toast('Clear one selection to compare another product.');
                return;
              }
              if (yes == true) {
                ids.add(r['id']);
              } else {
                ids.remove(r['id']);
              }
              update();
            },
          ),
        if (pair.length == 2)
          button('Compare selected', () => comparePair(pair, ingredient, cap)),
      ];
    });
  }

  Widget shelf() {
    final month = j.today.substring(0, 7);
    final spending = j.products
        .where(
          (r) =>
              r['state'] != 'Wish list' &&
              (r['bought'] ?? '').startsWith(month),
        )
        .fold<num>(0, (a, r) => a + (number(r['cost']) ?? 0));
    final list = j.products
        .where(
          (r) =>
              norm(
                '${titleOf(r)} ${r["role"]} ${r["barcode"] ?? ""}',
              ).contains(norm(query)) &&
              (filter == 'All' ||
                  r['state'] == filter ||
                  filter == 'Refill' && j.refillDue(r)),
        )
        .toList();
    list.sort(
      (a, b) => sort == 'Expiry'
          ? (limit(a) ?? '9999').compareTo(limit(b) ?? '9999')
          : titleOf(a).compareTo(titleOf(b)),
    );
    return screen('Shelf', [
      caption(
        '${j.products.length} ${j.products.length == 1 ? 'item' : 'items'} · $currency ${fmt(spending)} spent this month',
      ),
      gap,
      TextField(
        onChanged: (x) {
          query = x;
          redraw();
        },
        decoration: InputDecoration(
          hintText: 'Search your shelf',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: iconBtn('Scan barcode', Icons.qr_code_scanner, () async {
            final code = await scan('barcode');
            if (code == null) return;
            final r = j.products.where((r) => r['barcode'] == code).firstOrNull;
            if (r != null) {
              productDetail(r);
            } else {
              productForm(barcode: code);
            }
          }),
        ),
      ),
      button('Add product', () => productForm()),
      button(
        'Find products in India',
        () => discover(initial: query),
        secondary: true,
      ),
      if (j.products.isEmpty)
        panel([
          Text('Start with what you own', style: t.textTheme.titleLarge),
          small,
          caption(
            'A name and category are enough. Add a label, price or dose when you have it handy.',
          ),
        ])
      else ...[
        tile(
          'Compare & discover',
          'Check your labels, budget and preferences',
          Icons.balance_rounded,
          compare,
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final a in [
                'All',
                'Owned',
                'Refill',
                'Wish list',
                'Paused',
                'Finished',
                'Archived',
                'Avoid',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(a),
                    selected: filter == a,
                    onSelected: (_) {
                      filter = a;
                      redraw();
                    },
                  ),
                ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () {
              sort = sort == 'Name' ? 'Expiry' : 'Name';
              redraw();
            },
            icon: const Icon(Icons.sort),
            label: Text(sort),
          ),
        ),
        if (list.isEmpty) caption('No matching products.'),
        ...list.map(productTile),
      ],
    ]);
  }
}
