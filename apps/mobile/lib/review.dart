part of 'main.dart';

extension _Review on _App {
  Future<void> checkIn(String d, {RowData? original, String? meal}) async {
    final v = original == null
        ? <String, dynamic>{
            'id': id(),
            'date': selected.compareTo(j.today) > 0 ? j.today : selected,
            'dept': d,
            'time': DateFormat.Hm().format(j.now()),
            'meal': meal,
          }
        : copy(original);
    final metrics = <String>{
      ...List<String>.from(
        p[d == 'Skin'
                ? 'skinConcerns'
                : d == 'Body'
                ? 'bodyConcerns'
                : d == 'Hair'
                ? 'hairConcerns'
                : 'none'] ??
            [],
      ),
    };
    if (d == 'Hair') {
      metrics.addAll(['Scalp discomfort', 'Shedding', 'Breakage']);
    }
    if (d == 'Skin') metrics.addAll(['Dryness', 'Irritation']);
    await page(
      '$d check-in',
      (update) => [
        ...dateFields(v, ['date'], ['Recorded day'], update),
        if (d == 'Water')
          field(v, 'ml', 'Water in ml', type: TextInputType.number),
        if (d == 'Food') ...[
          field(v, 'meal', 'What did you eat?'),
          field(v, 'portions', 'Portions'),
        ],
        if (d == 'Sleep') ...[
          field(v, 'bed', 'Bedtime (HH:mm)'),
          field(v, 'wake', 'Wake time (HH:mm)'),
          caption('Use the day you woke up.'),
        ],
        if (d == 'Activity' || d == 'Habits') ...[
          field(v, 'session', 'Session or habit'),
          field(v, 'duration', 'Minutes', type: TextInputType.number),
        ],
        options(v, 'comfort', 'How did it feel?', [
          'Comfortable',
          'Neutral',
          'Uncomfortable',
        ], update),
        for (final k in metrics)
          options(v, k, k, ['None', 'Mild', 'Moderate', 'Strong'], update),
        field(v, 'tags', 'Tags'),
        field(v, 'notes', 'Private note', lines: 2),
        photoPicker(v, update),
        button('Save check-in', () async {
          if (v['date'] == null || v['date'].compareTo(j.today) > 0) {
            toast('Choose today or a past date.');
            return;
          }
          if (d == 'Water' && (number(v['ml']) ?? 0) <= 0) {
            toast('Enter a positive amount.');
            return;
          }
          if (d == 'Sleep') {
            int? parse(String? s) {
              if (s == null ||
                  !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(s)) {
                return null;
              }
              return int.parse(s.substring(0, 2)) * 60 +
                  int.parse(s.substring(3));
            }

            final start = parse(v['bed']), end = parse(v['wake']);
            if (start == null || end == null || start == end) {
              toast('Use two different 24-hour times, like 22:30 and 06:00.');
              return;
            }
            v['sleepMinutes'] = (end - start) % 1440;
          }
          if (!v.entries.any(
            (e) =>
                !['date', 'dept', 'id', 'time'].contains(e.key) &&
                e.value != null,
          )) {
            toast('Add an observation first.');
            return;
          }
          if (urgent(v['notes'] ?? '')) {
            await confirm('Get urgent help', library.last.$2, yes: 'Close');
          }
          final logs = data['logs'] as List;
          if (original == null) {
            logs.add(v);
          } else {
            logs[logs.indexOf(original)] = v;
          }
          back();
          save();
          alarms();
        }),
        if (original != null)
          button('Delete entry', () async {
            if (await confirm(
              'Delete entry?',
              'Its private photo will also be removed.',
            )) {
              data['logs'].remove(original);
              back();
              save();
            }
          }, secondary: true),
      ],
    );
  }

  List<Widget> logTiles(String? area, {String? on, String? since}) => [
    for (final r in j.logs.reversed.where(
      (r) =>
          (area == null || r['dept'] == area) &&
          (on == null || r['date'] == on) &&
          (since == null || r['date'].compareTo(since) >= 0) &&
          j.enabled.contains(r['dept']),
    ))
      tile(
        '${r["dept"]} · ${r["date"]}',
        r.entries
            .where(
              (e) =>
                  !['id', 'dept', 'date', 'photo', 'item'].contains(e.key) &&
                  e.value != null,
            )
            .map((e) => '${e.key} · ${e.value}')
            .join('\n'),
        r['photo'] == null ? Icons.edit_note : Icons.photo_outlined,
        () => checkIn(r['dept'], original: r),
      ),
  ];
  Widget progress() {
    final end = endOfReview ?? j.now();
    final since = day(offset(end, 1 - span));
    final report = j.summary(span, dept: dept, end: end);
    final entries = j.logs.where(
      (r) =>
          j.enabled.contains(r['dept']) &&
          (dept == null || r['dept'] == dept) &&
          r['date'].compareTo(since) >= 0 &&
          r['date'].compareTo(day(end)) <= 0,
    );
    final last = j.summary(span, dept: dept, end: offset(end, -span));
    final recentCosts = j.products.where(
      (r) =>
          r['state'] != 'Wish list' &&
          r['bought'] != null &&
          r['bought'].compareTo(since) >= 0 &&
          r['bought'].compareTo(day(end)) <= 0 &&
          (dept == null || roleDept(r['role']) == dept) &&
          number(r['cost']) != null,
    );
    final String reviewKey = '$since/${day(end)}';
    final review = j.data['reviews']?[reviewKey];
    num sum(String key) =>
        entries.fold<num>(0, (a, r) => a + (number(r[key]) ?? 0));
    final photos =
        j.logs
            .where(
              (r) =>
                  r['photo'] != null &&
                  r['date'].compareTo(day(end)) <= 0 &&
                  r['date'].compareTo(since) >= 0 &&
                  (dept == null || dept == r['dept']) &&
                  j.enabled.contains(r['dept']),
            )
            .toList()
          ..sort((a, b) => a['date'].compareTo(b['date']));
    final days = List.generate(span, (i) => day(offset(end, 1 - span + i)));
    return screen('Progress', [
      Wrap(
        spacing: 8,
        children: [
          for (final n in [7, 30, 90])
            ChoiceChip(
              label: Text('$n days'),
              selected: endOfReview == null && n == span,
              onSelected: (_) {
                span = n;
                endOfReview = null;
                redraw();
              },
            ),
          ActionChip(
            label: const Text('Dates'),
            avatar: const Icon(Icons.date_range_outlined, size: 18),
            onPressed: () async {
              final range = await showDateRangePicker(
                context: nav.currentContext!,
                firstDate: DateTime(2000),
                lastDate: j.now(),
                initialDateRange: DateTimeRange(
                  start: offset(end, 1 - span),
                  end: end,
                ),
              );
              if (range == null) return;
              final count = apart(range.end, range.start) + 1;
              if (count > 90) {
                toast('Choose up to 90 days.');
                return;
              }
              span = count;
              endOfReview = range.end;
              redraw();
            },
          ),
        ],
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final d in j.enabled)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(d),
                  selected: d == dept,
                  onSelected: (v) {
                    dept = v ? d : null;
                    redraw();
                  },
                ),
              ),
          ],
        ),
      ),
      panel([
        Text(
          report['due'] == 0
              ? 'Nothing due yet'
              : '${report["done"]} of ${report["due"]} completed',
          style: t.textTheme.titleLarge,
        ),
        small,
        caption(
          '${report["skip"]} skipped · ${report["missed"]} missed on past days\n${report["plannedMinutesDone"]} planned minutes completed',
        ),
        gap,
        LayoutBuilder(
          builder: (context, size) {
            final perRow = size.maxWidth >= 270 ? 7 : 4;
            final cellWidth = (size.maxWidth - (perRow - 1) * 4) / perRow - .01;
            return Wrap(
              spacing: 4,
              runSpacing: 6,
              children: [
                for (final date in days)
                  Builder(
                    builder: (c) {
                      final d = j.summary(
                        1,
                        dept: dept,
                        end: DateTime.parse(date),
                      );
                      return Semantics(
                        label: '$date, ${d["done"]} completed of ${d["due"]}',
                        button: true,
                        child: InkWell(
                          onTap: () {
                            this.date = DateTime.parse(date);
                            period = '';
                            switchTo(0);
                          },
                          child: Container(
                            width: cellWidth,
                            height: 56,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: d['done'] > 0
                                  ? colors.primary
                                  : colors.surface,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: FittedBox(
                              child: Text(
                                '${date.substring(8)}\n${d["due"] == 0 ? "–" : "${d["done"]}/${d["due"]}"}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: d['done'] > 0
                                      ? colors.onPrimary
                                      : colors.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            );
          },
        ),
        small,
        caption(
          '$since to ${day(end)} · tap a date for Today. A dash means no due steps.',
        ),
      ], tinted: true),
      heading(span == 7 ? 'Your week' : 'Your review'),
      if (dept == null && day(end) == j.today) ...trendWidgets(),
      if (span == 7 && dept == null && day(end) == j.today) ...[
        caption(progressNote(j)),
        if (report['checkIns'] > 0 || report['skip'] > 0)
          tile(
            'Try a lighter morning',
            'Review one optional change for the next seven days.',
            Icons.light_mode_outlined,
            () => weekEditor(),
          ),
      ],
      caption(
        report['checkIns'] == 0
            ? 'No comfort check-ins yet. Missing days are unknown.'
            : '${report["uncomfortable"]} uncomfortable out of ${report["checkIns"]} check-ins. Timing alone cannot show a cause.',
      ),
      if (last['checkIns'] > 0 && report['checkIns'] > 0)
        caption(
          'Previous $span days · ${last["uncomfortable"]} uncomfortable out of ${last["checkIns"]}. Compare the number of observations too.',
        ),
      if (recentCosts.isNotEmpty)
        caption(
          '$currency ${fmt(recentCosts.fold<num>(0, (n, r) => n + number(r["cost"])!))} across ${recentCosts.length} priced purchases',
        ),
      if (entries.any((r) => r['ml'] != null))
        caption(
          '${fmt(sum("ml"))} ml recorded · ${entries.where((r) => r["ml"] != null).map((r) => r["date"]).toSet().length} days',
        ),
      if (entries.any((r) => r['meal'] != null))
        caption(
          '${entries.where((r) => r["meal"] != null).length} meals logged',
        ),
      if (entries.any((r) => r['sleepMinutes'] != null))
        caption(
          '${fmt(sum("sleepMinutes") / 60 / entries.where((r) => r["sleepMinutes"] != null).length)} h average per logged sleep',
        ),
      if (entries.any((r) => r['duration'] != null))
        caption('${fmt(sum("duration"))} min of logged activity and habits'),
      if (span == 7)
        tile(
          review == null ? 'Reflect on this week' : 'Edit your reflection',
          review?['next'] ?? 'What worked? What would you change?',
          Icons.edit_note,
          () {
            final draft = review == null ? <String, dynamic>{} : copy(review);
            page(
              'Weekly reflection',
              (_) => [
                caption(
                  '$since to ${day(end)} · ${report["done"]} completed steps',
                ),
                field(draft, 'worked', 'What worked for you?', lines: 2),
                field(draft, 'hard', 'What felt difficult?', lines: 2),
                field(draft, 'next', 'One change for next week', lines: 2),
                button('Save reflection', () {
                  (data['reviews'] ??= <String, dynamic>{})[reviewKey] = draft;
                  save();
                  back();
                }),
                if (review != null)
                  button('Delete reflection', () {
                    data['reviews'].remove(reviewKey);
                    save();
                    back();
                  }, secondary: true),
              ],
            );
          },
        ),
      if (report['uncomfortable'] > 0)
        panel([
          const Text('Review discomfort before adding products.'),
          button('Review Shelf', () => switchTo(2)),
        ])
      else if (report['missed'] + report['skip'] >= 2)
        button(
          'Preview shorter routines',
          () => preview(j.propose(cap: 2, start: from)),
          secondary: true,
        ),
      button(
        'Ask about my week',
        () => openAsk('Help me review the last seven days.'),
        secondary: true,
      ),
      if (photos.length >= 2) ...[
        heading('First & latest photos'),
        caption('Use similar lighting, distance and framing.'),
        Row(
          children: [
            for (final r in [photos.first, photos.last])
              Expanded(
                child: Column(
                  children: [
                    Image.memory(base64Decode(r['photo']), height: 150),
                    Text(r['date']),
                  ],
                ),
              ),
          ],
        ),
      ],
      heading('Timeline'),
      if (j.products.isNotEmpty)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final r in j.products)
                FilterChip(
                  label: Text(titleOf(r)),
                  selected: focusProduct == r['id'],
                  onSelected: (x) {
                    focusProduct = x ? r['id'] : null;
                    redraw();
                  },
                ),
            ],
          ),
        ),
      for (final d in days.reversed) ...[
        for (final r in j.products.where(
          (r) =>
              (focusProduct == null || r['id'] == focusProduct) &&
              (dept == null || roleDept(r['role']) == dept) &&
              (r['created'] == d ||
                  r['updated'] == d && r['state'] == 'Paused'),
        ))
          caption(
            '$d · ${titleOf(r)} ${r["state"] == "Paused" && r["updated"] == d ? "paused" : "added"}',
          ),
        for (final e in j.events.values.where(
          (e) =>
              e['date'] == d &&
              e['status'] == 'Done' &&
              e['item'] != null &&
              (dept == null || e['snapshot']['dept'] == dept) &&
              (focusProduct == null || e['item'] == focusProduct),
        ))
          caption(
            '$d · ${e["snapshot"]["bottle"] ?? e["snapshot"]["name"]} used',
          ),
        ...logTiles(dept, on: d),
      ],
    ]);
  }

  Future<void> recipe({RowData? original}) async {
    final r = original == null
        ? <String, dynamic>{'id': id(), 'diet': 'Vegan'}
        : copy(original);
    await page(
      'Meal details',
      (update) => [
        field(r, 'name', 'Name'),
        field(r, 'minutes', 'Prep time (minutes)', type: TextInputType.number),
        options(r, 'diet', 'Suitable for', [
          'Vegan',
          'Vegetarian',
          'Omnivore',
        ], update),
        field(r, 'ingredients', 'Ingredients per serving', lines: 4),
        caption(
          'Enter comma separated quantities, for example Rice 70 g, Water 150 ml. Nutrition unknown.',
        ),
        SwitchListTile(
          title: const Text('Favourite'),
          value: r['fav'] == true,
          onChanged: (x) {
            r['fav'] = x;
            update();
          },
        ),
        button('Save meal', () {
          if (r['name'] == null ||
              r['diet'] == null ||
              (number(r['minutes']) ?? -1) < 0 ||
              !(r['ingredients'] ?? '')
                  .split(',')
                  .every((s) => ingredient.hasMatch(s.trim()))) {
            toast('Check name, time and ingredient format.');
            return;
          }
          if (original != null) {
            data['recipes'].remove(original);
          }
          data['recipes'].add(r);
          save();
          back();
        }),
      ],
    );
  }

  void mealPlanner() {
    final dates = List.generate(7, (i) => day(offset(j.now(), i)));
    const slots = ['Breakfast', 'Lunch', 'Dinner'];
    final keys = [
      for (final d in dates)
        for (final s in slots) '$d $s',
    ];
    final RowData meals = data['meals'];
    page('Seven days', (update) {
      final choices =
          rows(data['recipes']).where((r) => eligible(r, p)).toList()..sort(
            (a, b) => (b['fav'] == true ? 1 : 0) - (a['fav'] == true ? 1 : 0),
          );
      final shopping = groceries(
        keys
            .where(meals.containsKey)
            .map((k) => meals[k])
            .where((r) => eligible(r, p)),
      );
      return [
        caption(
          'Based on your exclusions, diet and prep time. Verify allergens. Quantities are per serving. Nutrition unknown.',
        ),
        if (choices.isEmpty)
          heading('No eligible meals yet')
        else
          button('Fill open meals', () {
            for (final (i, k) in keys.indexed) {
              meals[k] ??= {...choices[i % choices.length], 'servings': '1'};
            }
            save();
          }),
        button('Add a recipe', () => recipe(), secondary: true),
        ExpansionTile(
          title: const Text('Recipes and favourites'),
          children: [
            for (final r in rows(data['recipes']))
              tile(
                r['name'],
                eligible(r, p) ? r['ingredients'] : 'Excluded',
                r['fav'] == true ? Icons.star : Icons.restaurant_menu,
                () => recipe(original: r),
              ),
          ],
        ),
        ExpansionTile(
          title: Text('Shopping list · ${shopping.length}'),
          children: [
            for (final e in shopping.entries)
              CheckboxListTile(
                title: Text('${e.key} · ${fmt(e.value)}'),
                value: data['shopping']?['${e.key}/${e.value}'] == true,
                onChanged: (x) {
                  (data['shopping'] ??= {})['${e.key}/${e.value}'] = x;
                  save();
                },
              ),
          ],
        ),
        for (final d in dates) ...[
          heading(DateFormat.MMMEd().format(DateTime.parse(d))),
          for (final s in slots)
            Builder(
              builder: (_) {
                final k = '$d $s';
                final m = meals[k];
                return tile(
                  s,
                  m == null
                      ? 'Choose a meal'
                      : eligible(m, p)
                      ? '${m["name"]} · ${m["servings"]} serving(s)'
                      : 'Review exclusions and swap',
                  Icons.restaurant_outlined,
                  () => page(
                    s,
                    (_) => [
                      if (m != null) ...[
                        heading(m['name']),
                        caption(m['ingredients']),
                        if (d == j.today)
                          button(
                            'Log meal',
                            () => checkIn('Food', meal: m['name']),
                          ),
                        button('Change servings', () async {
                          final n = number(await askText('Servings'));
                          if (n != null && n > 0) {
                            m['servings'] = fmt(n);
                            save();
                            back();
                          }
                        }, secondary: true),
                        button('Remove meal', () {
                          meals.remove(k);
                          save();
                          back();
                        }, secondary: true),
                      ],
                      heading('Choose a meal'),
                      for (final r in choices)
                        tile(
                          r['name'],
                          '${r["minutes"]} min · ${r["ingredients"]}',
                          Icons.add,
                          () {
                            meals[k] = {
                              ...r,
                              'servings': m?['servings'] ?? '1',
                            };
                            save();
                            back();
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ];
    });
  }
}
