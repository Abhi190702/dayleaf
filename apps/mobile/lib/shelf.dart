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
        Image.memory(base64Decode(v['photo']), height: 180),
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
    String? barcode,
    bool repeat = false,
  }) async {
    final v = original == null
        ? <String, dynamic>{
            'id': id(),
            'state': 'Owned',
            'unit': 'ml',
            'barcode': barcode,
            'slot': 'Morning',
          }
        : copy(original);
    if (repeat) {
      for (final k in [
        'initial',
        'opened',
        'expiry',
        'bought',
        'feedback',
        'photo',
        'reaction',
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
        options(v, 'unit', 'Unit', ['ml', 'g', 'pieces'], update),
        for (final (k, label) in [
          ('size', 'Full size'),
          ('initial', 'Remaining before logged uses'),
          ('dose', 'Amount per use'),
          ('cost', 'Price ($currency)'),
          ('low', 'Low stock threshold'),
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
      final available = j.left(r);
      final issue = j.blocked(r, j.today);
      return [
        if (r['photo'] != null)
          Image.memory(base64Decode(r['photo']), height: 185),
        Text('${r["role"]} · ${r["state"]}', style: t.textTheme.titleLarge),
        panel([
          Text(stock(r), style: t.textTheme.titleLarge),
          small,
          caption(
            '${uses.length} uses · last ${uses.lastOrNull?["date"] ?? "—"}',
          ),
          if (dose != null && cost != null)
            caption('$currency ${fmt(cost * dose)} per standard use'),
          if (available != null && dose != null && uses.length > 1)
            caption(
              'About ${(available / dose * (apart(j.now(), DateTime.parse(uses.first["date"])) + 1) / uses.length).floor()} days left at logged frequency and standard dose',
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
        heading('Your experience'),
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

  void compare() {
    final v = <String, dynamic>{'budget': p['budget']};
    page('Find a fit', (update) {
      final candidates = j.products
          .where((r) => v['role'] == null || r['role'] == v['role'])
          .toList();
      String? issue(RowData r) {
        if (number(v['budget']) != null &&
            (number(r['cost']) ?? 0) > number(v['budget'])!) {
          return 'Over budget';
        }
        return j.blocked(r, j.today, suggest: false) ??
            (r['cleared'] == true ? null : 'Check directions');
      }

      candidates.sort(
        (a, b) => ((issue(a) == null ? 0 : 1) - (issue(b) == null ? 0 : 1)) != 0
            ? (issue(a) == null ? -1 : 1)
            : (number(a['cost']) ?? 1e9).compareTo(number(b['cost']) ?? 1e9),
      );
      return [
        caption(
          'Owned and reviewed first, then lowest bottle price. Compare unit prices only for matching units. Check packaging for missing information.',
        ),
        options(v, 'role', 'Category', roles, update),
        field(v, 'budget', 'Budget ($currency)', changed: update),
        field(v, 'search', 'Ingredient', changed: update),
        heading('Owned options'),
        if (!candidates.any((r) => issue(r) == null))
          caption(
            'No confirmed match. Check a complete label and directions before adding a product. You can leave this step out.',
          ),
        for (final r
            in candidates
                .where((r) => issue(r) == null)
                .take(3)
                .followedBy(candidates.where((r) => issue(r) != null)))
          panel([
            Text(titleOf(r), style: t.textTheme.titleLarge),
            small,
            caption(
              '$currency ${fmt(number(r["cost"]))} · ${fmt(unitPrice(r))} / ${r["unit"]}\n${r["source"] ?? "User entry"} · ${r["updated"]}\n${issue(r) ?? "Owned · label and frequency reviewed"}\n${r["feedback"] ?? r["reaction"] ?? "No feedback"}',
            ),
            if (v['search'] != null) Text(labelMatch(r, v['search'])),
            if (issue(r) == null)
              button('Preview in routine', () async {
                final w = j.plan(from).map(copy).toList();
                await stepEditor(
                  w,
                  null,
                  from,
                  name: r['role'],
                  item: r['id'],
                  area: roleDept(r['role']),
                );
                preview(w);
              }, secondary: true),
            TextButton(
              onPressed: () => productDetail(r),
              child: const Text('Details'),
            ),
          ]),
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
                  filter == 'Refill' &&
                      (r['refill'] == true ||
                          (j.left(r) ?? 1e9) <= (number(r['low']) ?? 0) ||
                          (limit(r) ?? '9999').compareTo(
                                day(offset(j.now(), 14)),
                              ) <=
                              0)),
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
