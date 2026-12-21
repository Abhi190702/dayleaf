part of 'main.dart';

extension _Care on _App {
  String get from => j.plans.isEmpty ? j.today : day(offset(j.now(), 1));
  List<Widget> planCards(List<RowData> steps, {void Function(int)? edit}) {
    return [
      if (steps.isEmpty)
        panel([
          const Text('No steps yet'),
          caption(
            'Choose a focus or add your own step. Your time limits may also leave a routine empty.',
          ),
        ]),
      for (final time in periods)
        if (steps.any((s) => s['slot'] == time)) ...[
          heading(time),
          for (final (index, s) in steps.indexed)
            if (s['slot'] == time)
              ListTile(
                title: Text('${s["name"]} · ${s["minutes"]} min'),
                subtitle: Text(
                  [
                    s['bottle'],
                    s['mode'],
                    (s['days'] as List?)?.join(' '),
                    s['reason'],
                    if (s['paused'] == true) 'Paused',
                  ].whereType<String>().join('\n'),
                ),
                trailing: Icon(
                  s['locked'] == true
                      ? Icons.lock_outline
                      : edit != null
                      ? Icons.edit_outlined
                      : Icons.schedule,
                ),
                onTap: edit == null ? null : () => edit(index),
              ),
        ],
      for (final r in j.products)
        if (!steps.any((s) => s['item'] == r['id']))
          caption(
            '${titleOf(r)} · ${j.blocked(r, from) ?? "No matching slot or another product chosen."}',
          ),
    ];
  }

  Future<bool> apply(List<RowData> steps, String start, {String? base}) async {
    try {
      final staged = Journal(copy(data), clock: j.now)
        ..approve(steps, start, base: base);
      return durable(staged.data);
    } on StateError catch (e) {
      toast(e.message);
      return false;
    }
  }

  Future<void> preview(
    List<RowData> draft, {
    bool initial = false,
    String? starts,
    String? revision,
  }) async {
    final start = starts ?? from, base = revision ?? j.revision;
    final old = j.plan(start);
    var work = draft.map(copy).toList();
    await page(
      'Review routine',
      (update) => [
        Text(
          'From ${DateFormat.MMMEd().format(DateTime.parse(start))}',
          style: t.textTheme.titleLarge,
        ),
        small,
        caption(
          'Steps · ${old.length} before, ${work.length} after · scheduled reminders follow your changes. Tap any step to edit or pause it.',
        ),
        if (old.isNotEmpty)
          ExpansionTile(
            title: const Text('Current routine'),
            children: planCards(old),
          ),
        ...planCards(
          work,
          edit: (i) async {
            await stepEditor(work, i, start);
            update();
          },
        ),
        button('Add step', () async {
          await stepEditor(work, null, start);
          update();
        }, secondary: true),
        button('Simplify to 2 min per routine', () {
          work = j.propose(cap: 2, start: start);
          update();
        }, secondary: true),
        button('Use this plan', () async {
          if (await apply(work, start, base: base)) {
            final applied = j.revision;
            back();
            if (initial) completeSetup();
            toast(
              'Plan saved',
              undo: () {
                if (j.revision == applied) apply(old, start, base: applied);
              },
            );
          }
        }),
        button('Keep current plan', back, secondary: true),
      ],
    );
  }

  Future<void> stepEditor(
    List<RowData> work,
    int? i,
    String start, {
    String? name,
    String? item,
    String? area,
  }) async {
    final v = i == null
        ? <String, dynamic>{
            'id': id(),
            'name': name,
            'dept': area ?? j.enabled.firstOrNull ?? 'Habits',
            'minutes': '1',
            'slot': j.product(item)?['slot'] ?? 'Morning',
            'start': start,
            'mode': 'Weekdays',
            'days': [...week],
            'item': item,
          }
        : copy(work[i]);
    await page(
      i == null ? 'New step' : 'Edit step',
      (update) => [
        field(v, 'name', 'Step name'),
        options(v, 'dept', 'Care area', j.enabled, update),
        options(v, 'slot', 'Routine', periods, update),
        field(v, 'minutes', 'Minutes', type: TextInputType.number),
        options(v, 'mode', 'Repeat', [
          'Weekdays',
          'Interval',
          'After completion',
          'Wash days',
          'Once',
        ], update),
        if (v['mode'] == 'Weekdays')
          options(v, 'days', 'Days', week, update, multi: true),
        if (['Interval', 'After completion'].contains(v['mode']))
          field(v, 'interval', 'Every N days', type: TextInputType.number),
        ...dateFields(
          v,
          ['start', 'end'],
          ['First day', 'Optional end'],
          update,
        ),
        heading('Link a bottle'),
        tile(
          'No product',
          '',
          v['item'] == null ? Icons.check_circle : Icons.circle_outlined,
          () {
            v.remove('item');
            update();
          },
        ),
        for (final r in j.products)
          tile(
            titleOf(r),
            j.blocked(r, start, suggest: false) ??
                r['directions'] ??
                'Follow packaging',
            v['item'] == r['id'] ? Icons.check_circle : Icons.circle_outlined,
            () {
              v['item'] = r['id'];
              update();
            },
          ),
        SwitchListTile(
          title: const Text('Keep in future proposals'),
          value: v['locked'] == true,
          onChanged: (x) {
            v['locked'] = x;
            update();
          },
        ),
        SwitchListTile(
          title: const Text('Pause this step'),
          value: v['paused'] == true,
          onChanged: (x) {
            v['paused'] = x;
            update();
          },
        ),
        button('Save step', () {
          if (v['name'] == null ||
              !j.enabled.contains(v['dept']) ||
              v['slot'] == null ||
              v['mode'] == null ||
              (int.tryParse(v['minutes'] ?? '') ?? 0) < 1 ||
              v['start'] == null ||
              (v['end'] ?? '9999').compareTo(v['start']) < 0) {
            toast(
              'Choose an enabled area, name, time, repeat and valid dates.',
            );
            return;
          }
          if (['Interval', 'After completion'].contains(v['mode']) &&
              (int.tryParse(v['interval'] ?? '') ?? 0) < 1) {
            toast('Enter a positive interval.');
            return;
          }
          if (v['mode'] == 'Wash days') v['days'] = p['wash'];
          final r = j.product(v['item']);
          v['bottle'] = r == null ? null : titleOf(r);
          v['custom'] = true;
          v['reason'] = 'Your own step';
          if (i == null) {
            work.add(v);
          } else {
            work[i] = v;
          }
          back();
        }),
        if (i != null) ...[
          if (i > 0)
            button('Move earlier', () {
              work.insert(i - 1, work.removeAt(i));
              back();
            }, secondary: true),
          button('Remove step', () {
            work.removeAt(i);
            back();
          }, secondary: true),
        ],
      ],
    );
  }

  Future<void> importRoutine() async {
    final v = <String, dynamic>{};
    await page(
      'Import routine',
      (update) => [
        caption(
          'One step per line. Review the names and matching bottles before saving.',
        ),
        field(v, 'lines', 'My routine', lines: 6),
        button('Review steps', () {
          if (v['lines'] == null) return;
          if (j.enabled.isEmpty) {
            toast('Choose a care area first.');
            return;
          }
          final work = j.plan(from).map(copy).toList();
          for (final line
              in v['lines']
                  .toString()
                  .split('\n')
                  .where((s) => s.trim().isNotEmpty)) {
            final r = j.products
                .where((r) => norm(line).contains(norm(r['name'])))
                .firstOrNull;
            work.add({
              'id': id(),
              'name': line,
              'dept': j.enabled.first,
              'item': r?['id'],
              'bottle': r == null ? null : titleOf(r),
              'custom': true,
              'slot': r?['slot'] ?? 'Morning',
              'minutes': '1',
              'days': [...week],
              'mode': 'Weekdays',
              'start': from,
            });
          }
          back();
          preview(work);
        }),
      ],
    );
  }

  Widget care() => screen('Care', [
    caption('Build a rhythm that suits you.'),
    for (final d in j.enabled)
      tile(
        d,
        '${j.plan(from).where((s) => s["dept"] == d && s["paused"] != true).length} active steps',
        icons[d] ?? Icons.interests_outlined,
        () => department(d),
      ),
    tile(
      'Goals & progress',
      p['goals'] ?? 'Set your priorities and see the next step',
      Icons.track_changes,
      focusPage,
    ),
    button('Choose care areas', editProfile, secondary: true),
    if (j.enabled.isNotEmpty) ...[
      heading('Your routines'),
      button('Edit routine', () => preview(j.plan(from))),
      ...weekActions(),
      button(
        'Suggest a plan',
        () => preview(j.propose(start: from)),
        secondary: true,
      ),
      tile(
        'Plan history',
        '${j.plans.length} saved versions',
        Icons.history,
        () => page(
          'Plan history',
          (_) => [
            for (final v in j.plans.reversed)
              tile(
                'From ${v["from"]}',
                '${v["steps"].length} steps · review to restore',
                Icons.restore,
                () => preview(rows(v['steps'])),
              ),
          ],
        ),
      ),
    ],
  ]);
  void department(String d) {
    final washes =
        j.events.values
            .where(
              (e) =>
                  e['status'] == 'Done' && e['snapshot']['mode'] == 'Wash days',
            )
            .map((e) => e['date'] as String)
            .toList()
          ..sort();
    page(
      d,
      (_) => [
        if (d == 'Food') button('Plan meals & shopping', mealPlanner),
        if (d == 'Hair' && washes.isNotEmpty)
          caption(
            '${apart(j.now(), DateTime.parse(washes.last))} days since wash day',
          ),
        ...planCards(j.plan(from).where((s) => s['dept'] == d).toList()),
        button('Edit routine', () => preview(j.plan(from))),
        ...weekActions(),
        button('Log $d', () => checkIn(d), secondary: true),
        heading('Linked products'),
        for (final r in j.products.where((r) => roleDept(r['role']) == d))
          productTile(r),
        button(
          'Ask about $d',
          () => openAsk('Can you help me review my $d routine?'),
          secondary: true,
        ),
        heading('History'),
        ...logTiles(d),
      ],
    );
  }

  void mark(RowData s, String status, {num? amount, String? target}) {
    try {
      j.record(s, selected, status, amount: amount, target: target);
      save();
      alarms();
    } on StateError catch (e) {
      toast(e.message);
    }
  }

  void unmark(String key) {
    try {
      j.undo(key);
      save();
      alarms();
    } on StateError catch (e) {
      toast(e.message);
    }
  }

  void detail(RowData s) {
    final key = '$selected/${s["id"]}';
    final r = j.product(s['item']);
    page(
      s['name'],
      (_) => [
        caption('${s["dept"]} · ${s["minutes"]} min · ${s["slot"]}'),
        gap,
        Text(s['reason'] ?? 'Your routine'),
        if (r != null) ...[
          productTile(r),
          Text(r['directions'] ?? 'Check printed directions.'),
          if (j.blocked(r, selected, suggest: false) != null)
            Text(j.blocked(r, selected, suggest: false)!),
        ],
        if (j.events[key] != null)
          button('Undo', () {
            unmark(key);
            back();
          })
        else if (selected.compareTo(j.today) <= 0) ...[
          button('Done', () {
            back();
            mark(s, 'Done');
          }),
          if (r != null)
            button('Record a different amount', () async {
              final x = number(await askText('Amount in ${r["unit"]}'));
              if (x != null) {
                back();
                mark(s, 'Done', amount: x);
              }
            }, secondary: true),
          button('Skip today', () {
            back();
            mark(s, 'Skip');
          }, secondary: true),
          if (selected == j.today)
            button('Snooze 30 minutes', () {
              back();
              mark(
                s,
                'Snooze',
                target: j
                    .now()
                    .add(const Duration(minutes: 30))
                    .toIso8601String(),
              );
            }, secondary: true),
          button('Move to tomorrow', () {
            back();
            mark(s, 'Moved', target: day(offset(date, 1)));
          }, secondary: true),
        ],
        button(
          'Ask about this',
          () => openAsk('Why is ${s["name"]} in my routine?'),
          secondary: true,
        ),
      ],
    );
  }

  Widget task(RowData s) {
    final key = '$selected/${s["id"]}', e = j.events[key];
    final done = e?['status'] == 'Done', snoozed = e?['status'] == 'Snooze';
    final title = s['name'] as String;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        done
            ? Icons.check_circle_rounded
            : e == null
            ? Icons.radio_button_unchecked_rounded
            : Icons.schedule,
        color: colors.primary,
        size: 26,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          decoration: done ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text(
        [
          s['bottle'],
          if (s['at'] != null) 'Reminder · ${s["at"]}',
          '${s["minutes"]} min',
          if (snoozed)
            'Until ${DateFormat.Hm().format(DateTime.parse(e["target"]))}'
          else if (e != null)
            e['status'],
        ].whereType<String>().join(' · '),
      ),
      trailing: iconBtn(
        'Details for $title',
        Icons.chevron_right_rounded,
        () => detail(s),
      ),
      onTap: () {
        if (selected.compareTo(j.today) > 0) {
          detail(s);
          return;
        }
        if (e != null && !snoozed) {
          unmark(key);
        } else {
          mark(s, 'Done');
        }
      },
    );
  }

  Widget today() {
    final all = j.scheduled(selected);
    bool pending(RowData s) => ![
      'Done',
      'Skip',
      'Moved',
    ].contains(j.events['$selected/${s["id"]}']?['status']);
    final current =
        periods[j.now().hour < 12
            ? 0
            : j.now().hour < 17
            ? 1
            : 2];
    final slot = period.isNotEmpty
        ? period
        : all.any((s) => s['slot'] == current)
        ? current
        : all.where(pending).firstOrNull?['slot'] ??
              all.firstOrNull?['slot'] ??
              current;
    final tasks = all.where((s) => s['slot'] == slot).toList();
    final left = tasks.where(pending).toList();
    final minutes = left.fold<int>(0, (n, s) => n + int.parse(s['minutes']));
    void shift(int n) {
      date = offset(date, n);
      period = '';
      redraw();
    }

    return screen(selected == j.today ? 'Today' : DateFormat.EEEE().format(date), [
      Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () {
                date = j.now();
                period = '';
                redraw();
              },
              child: Text(
                DateFormat('EEEE, d MMMM').format(date),
                style: t.textTheme.titleMedium,
              ),
            ),
          ),
          iconBtn('Previous day', Icons.chevron_left, () => shift(-1)),
          iconBtn('Next day', Icons.chevron_right, () => shift(1)),
        ],
      ),
      if (all.isEmpty)
        panel([
          const Center(
            child: CustomPaint(size: Size(174, 140), painter: Botanical()),
          ),
          gap,
          Text('A little room in your day', style: t.textTheme.titleLarge),
          small,
          caption(
            'Nothing scheduled. Choose what matters to you or review a new routine.',
          ),
          button(
            j.enabled.isEmpty ? 'Choose care areas' : 'Build my routine',
            j.enabled.isEmpty
                ? editProfile
                : () => preview(j.propose(start: from)),
          ),
        ])
      else ...[
        panel([
          Row(
            children: [
              Expanded(child: Text(slot, style: t.textTheme.titleLarge)),
              Text('${tasks.length - left.length} / ${tasks.length}'),
            ],
          ),
          small,
          caption(
            left.isEmpty
                ? 'All caught up'
                : '${left.length} ${left.length == 1 ? "step" : "steps"} left · about $minutes min',
          ),
          gap,
          LinearProgressIndicator(
            value: (tasks.length - left.length) / tasks.length,
            minHeight: 5,
            borderRadius: BorderRadius.circular(8),
          ),
          small,
          ...tasks.map(task),
          if (left.isNotEmpty && selected.compareTo(j.today) <= 0)
            button(
              'Start routine',
              () => page(slot, (_) {
                final next = tasks.where(pending).firstOrNull;
                return next == null
                    ? [heading('All caught up'), button('Finish', back)]
                    : [
                        heading(next['name']),
                        caption(next['reason'] ?? ''),
                        task(next),
                        button('Done & next', () => mark(next, 'Done')),
                        button(
                          'Skip',
                          () => mark(next, 'Skip'),
                          secondary: true,
                        ),
                      ];
              }),
            ),
        ]),
        if (tasks.length < all.length) heading('Other routines'),
        for (final time in periods)
          if (time != slot && all.any((s) => s['slot'] == time))
            tile(
              time,
              '${all.where((s) => s["slot"] == time && pending(s)).length} left',
              time == 'Evening'
                  ? Icons.nights_stay_outlined
                  : Icons.light_mode_outlined,
              () {
                period = time;
                redraw();
              },
            ),
      ],
      if (selected == j.today) ...[
        for (final r in j.products.where(j.refillDue).take(3))
          tile(
            'Review · ${titleOf(r)}',
            j.bottleStatus(r),
            Icons.inventory_2_outlined,
            () => productDetail(r),
          ),
        tile(
          'Goals & progress',
          p['goals'] ?? 'Check this week and plan your next step',
          Icons.track_changes,
          focusPage,
        ),
      ],
      if (j.enabled.isNotEmpty && selected.compareTo(j.today) <= 0) ...[
        heading('Quick check-in'),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          children: [
            for (final d in j.enabled)
              ActionChip(
                avatar: Icon(icons[d] ?? Icons.add, size: 19),
                label: Text(d),
                onPressed: () => checkIn(d),
              ),
          ],
        ),
        if (j.enabled.contains('Water'))
          tile(
            'Add 250 ml',
            '${fmt(j.logs.where((l) => l["date"] == selected && l["dept"] == "Water").fold<num>(0, (n, l) => n + (number(l["ml"]) ?? 0)))} ml logged ${p["water"] == null ? "" : "/ ${p['water']} ml"}',
            Icons.add_circle_outline,
            () {
              final r = {
                'id': id(),
                'date': selected,
                'dept': 'Water',
                'ml': '250',
              };
              data['logs'].add(r);
              save();
              toast(
                'Water saved',
                undo: () {
                  data['logs'].remove(r);
                  save();
                },
              );
            },
          ),
        if (j.enabled.contains('Food'))
          tile(
            'Meals & shopping',
            'Review your week',
            Icons.restaurant_outlined,
            mealPlanner,
          ),
        ...logTiles(null, on: selected),
      ],
    ]);
  }
}
