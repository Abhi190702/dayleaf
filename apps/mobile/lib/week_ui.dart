part of 'main.dart';

extension _Week on _App {
  Future<bool> durable(RowData next, {bool permissions = false}) async {
    if (commitGate.busy || sending) return false;
    final target = j;
    final store = vault;
    if (store == null && widget.fixture == null) return false;
    try {
      final operation = commitGate.persist(target, next, (state) async {
        if (store != null) await store.save(state);
      });
      redraw();
      await operation;
    } catch (_) {
      toast('Could not save changes. Check storage and retry.');
      return false;
    } finally {
      redraw();
    }
    if (j0 != target) return false;
    pendingWeek = null;
    if (permissions && widget.fixture == null) {
      try {
        await device.invokeMethod<bool>('permission');
      } catch (_) {
        alarmIssue = 'Reminders pending.';
      }
    }
    if (j0 != target) return false;
    await alarms();
    return true;
  }

  List<Widget> weekActions() => [
    tile(
      'Plan seven days',
      'Choose days, minutes and reminders',
      Icons.date_range_outlined,
      () => weekEditor(),
    ),
    if (alarmIssue != null) caption(alarmIssue!),
    if (data['receipt'] != null)
      tile(
        'Undo week changes',
        '${data["receipt"]["start"]} – ${data["receipt"]["end"]} · Completed steps stay in your journal.',
        Icons.undo_rounded,
        () async {
          final key = data['receipt']['key'];
          if (!await confirm(
            'Undo week changes?',
            'Restore uncompleted dates. Logged use and unrelated edits stay.',
          )) {
            return;
          }
          try {
            if (await durable(undoWeek(j, key))) toast('Week changes undone.');
          } on StateError catch (e) {
            toast(e.message);
          }
        },
      ),
  ];

  Future<void> weekEditor([WeekDraft? original]) async {
    final owner = uid;
    final intent = original?.intent ?? WeekIntent.interpret('', j);
    final form = <String, dynamic>{
      'start': intent.start,
      'minutes': '${intent.limit}',
      'wash': [
        ...intent.wash.where((w) => w != intent.moveFrom),
        if (intent.moveTo != null && !intent.wash.contains(intent.moveTo))
          intent.moveTo!,
      ],
      'areas': [...intent.areas],
      'skin': intent.skinTime,
      'hair': intent.hairTime,
      if (intent.budget != null) 'budget': fmt(intent.budget! / 100),
    };
    await page(
      'Plan seven days',
      (update) => [
        panel([
          heading('One week at a time'),
          caption(
            'Your regular routine returns on day eight. This preview uses your profile, active schedule, recent comfort and reviewed shelf. Purchases are optional.',
          ),
        ], tinted: true),
        field(form, 'start', 'First day · YYYY-MM-DD'),
        options(form, 'areas', 'Include', j.enabled, update, multi: true),
        field(
          form,
          'minutes',
          'Morning limit · minutes',
          type: TextInputType.number,
        ),
        if ((form['areas'] as List).contains('Hair'))
          options(form, 'wash', 'Wash days', week, update, multi: true),
        field(
          form,
          'skin',
          'Morning skin reminder · HH:mm',
          hint: 'Default from settings',
        ),
        field(
          form,
          'hair',
          'Evening hair reminder · HH:mm',
          hint: 'Default from settings',
        ),
        field(
          form,
          'budget',
          'New spending limit · ${p["currency"]}',
          type: const TextInputType.numberWithOptions(decimal: true),
        ),
        gap,
        button('Preview changes', () {
          if (owner != uid) return;
          try {
            if (form['budget'] != null && minorUnits(form['budget']) == null) {
              throw const FormatException();
            }
            final d = WeekDraft.build(
              original?.viewOf(j) ?? j,
              uid,
              WeekIntent(
                start: form['start'] ?? '',
                limit: int.parse(form['minutes'] ?? ''),
                areas: List<String>.from(form['areas']),
                wash: List<String>.from(form['wash']),
                skinTime: form['skin'],
                hairTime: form['hair'],
                budget: minorUnits(form['budget']),
              ),
            );
            back();
            if (original != null) back();
            reviewWeek(d);
          } on StateError catch (e) {
            toast(e.message);
          } catch (_) {
            toast(
              'Check date, minutes, budget and 24-hour times between 07:00 and 21:59.',
            );
          }
        }),
      ],
    );
  }

  Future<void> reviewWeek(WeekDraft draft) async {
    if (draft.owner != uid ||
        !draft.matches(j) ||
        !j.now().isBefore(draft.until)) {
      toast(
        'Your records changed or this preview expired. Start a fresh week.',
      );
      return;
    }
    pendingWeek = draft;
    var selected = draft.intent.start;
    var enable = data['remind'] == true;
    final changedTimes =
        draft.intent.skinTime != null || draft.intent.hairTime != null;
    await page('Your week', (update) {
      final d = draft;
      final food = d.mealChanges.isNotEmpty;
      final meal = d.mealChanges['$selected ${d.mealSlot}'];
      final steps = d.after[selected]!;
      final old = d.before[selected]!;
      final removed = old.where((s) => !steps.any((v) => s['id'] == v['id']));
      final total = old
          .where((s) => s['slot'] == 'Morning')
          .fold<int>(0, (a, s) => a + int.parse(s['minutes']));
      return [
        panel([
          Row(
            children: [
              Icon(
                Icons.calendar_month_outlined,
                size: 18,
                color: colors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: caption(
                  '${DateFormat.MMMd().format(DateTime.parse(d.intent.start))} – ${DateFormat.yMMMd().format(DateTime.parse(d.end))}',
                ),
              ),
            ],
          ),
          heading(
            food
                ? '${d.mealSlot} for the week'
                : '${d.intent.limit} min mornings',
          ),
          Text(
            '${d.changedDates.where((k) => !d.skipped.contains(k)).length} days with changes · No purchases',
          ),
          if (d.intent.budget != null)
            caption(
              '${p["currency"]} 0 / ${fmt(d.intent.budget! / 100)} new spend',
            ),
          if (!food)
            caption(
              'Unlinked steps are reminders only. Log a use to update stock.',
            ),
        ], tinted: true),
        gap,
        Wrap(
          spacing: 6,
          children: [
            for (final day in d.after.keys)
              ChoiceChip(
                label: Text(DateFormat('EEE d').format(DateTime.parse(day))),
                selected: selected == day,
                onSelected: (_) {
                  selected = day;
                  update();
                },
              ),
          ],
        ),
        if (food) ...[
          if (meal != null)
            tile(
              meal['name'],
              '${meal["minutes"]} min · ${meal["servings"]} servings\n${meal["ingredients"]}',
              Icons.restaurant,
              () async {
                final amount = int.tryParse(
                  await askText('Servings · 1 to 12') ?? '',
                );
                if (amount != null && amount >= 1 && amount <= 12) {
                  meal['servings'] = '$amount';
                  update();
                }
              },
            )
          else
            caption('Keeping your existing meal.'),
          ExpansionTile(
            title: const Text('Shopping totals'),
            children: [
              for (final e in groceries(
                d.mealChanges.entries
                    .where((e) => !d.skipped.contains(e.key.split(' ').first))
                    .map((e) => e.value),
              ).entries)
                ListTile(title: Text(e.key), trailing: Text(fmt(e.value))),
            ],
          ),
        ],
        if (d.changedDates.contains(selected))
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: !d.skipped.contains(selected),
            title: Text(
              'Include ${DateFormat.MMMMEEEEd().format(DateTime.parse(selected))}',
            ),
            onChanged: (v) {
              if (v == true) {
                d.skipped.remove(selected);
              } else {
                d.skipped.add(selected);
              }
              update();
            },
          ),
        if (!food)
          caption(
            'Morning   ${d.minutes(selected, "Morning")} min${total != d.minutes(selected, "Morning") ? " (was $total)" : ""}    ·    Evening   ${d.minutes(selected, "Evening")} min',
          ),
        for (final slot in periods)
          for (final s in steps.where((s) => s['slot'] == slot))
            Builder(
              builder: (_) {
                final was = old.where((v) => v['id'] == s['id']).firstOrNull;
                final locked =
                    s['locked'] == true ||
                    j.events.containsKey('$selected/${s["id"]}');
                return tile(
                  '${s["name"]} · ${s["minutes"]} min',
                  [
                    s['at'] ?? slot,
                    s['bottle'] ??
                        (s['role'] == null ? 'Personal' : 'Unlinked'),
                    if (was == null)
                      'New'
                    else ...[
                      if (was['at'] != s['at'])
                        'Was ${was["at"] ?? "default time"}',
                      if (was['minutes'] != s['minutes'])
                        'Was ${was["minutes"]} min',
                      if (was['item'] != s['item'])
                        'Was ${was["bottle"] ?? "unlinked"}',
                    ],
                  ].join(' · '),
                  locked
                      ? Icons.lock_outline
                      : (slot == 'Morning'
                            ? Icons.wb_sunny_outlined
                            : slot == 'Evening'
                            ? Icons.bedtime_outlined
                            : Icons.schedule),
                  () {
                    if (locked) {
                      toast('Protected step');
                      return;
                    }
                    void change(WeekKind kind, Object value) {
                      try {
                        d.revise(
                          j,
                          WeekOp(kind, '$selected/${s["id"]}', value),
                        );
                        back();
                        update();
                      } catch (_) {
                        toast('Check this change and try again.');
                      }
                    }

                    page(
                      'Edit this day',
                      (refresh) => [
                        heading(s['name']),
                        caption(s['reason'] ?? 'Your routine'),
                        tile(
                          'Duration',
                          '${s["minutes"]} min',
                          Icons.timer_outlined,
                          () async {
                            final v = int.tryParse(
                              await askText('Minutes') ?? '',
                            );
                            if (v != null) change(WeekKind.duration, v);
                          },
                        ),
                        tile(
                          'Reminder',
                          s['at'] ?? slot,
                          Icons.alarm,
                          () async {
                            final v = await askText('Time · HH:mm');
                            if (v != null) change(WeekKind.reminder, v);
                          },
                        ),
                        heading('Move to'),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final w in week)
                              ActionChip(
                                label: Text(w),
                                onPressed: () => change(WeekKind.move, w),
                              ),
                          ],
                        ),
                        if (s['role'] != null)
                          for (final r
                              in d.viewOf(j).choices(s['role'], selected))
                            tile(
                              titleOf(r),
                              'Swap · owned',
                              Icons.swap_horiz,
                              () => change(WeekKind.swap, r['id']),
                            ),
                        button(
                          'Skip this occurrence',
                          () => change(WeekKind.pause, true),
                          secondary: true,
                        ),
                      ],
                    );
                  },
                );
              },
            ),
        for (final s in removed)
          caption('Removed · ${s["name"]} · ${s["slot"]}'),
        for (final note in d.notes) caption(note),
        for (final issue in d.issues)
          ListTile(leading: const Icon(Icons.info_outline), title: Text(issue)),
        if (!food && data['remind'] != true)
          SwitchListTile(
            value: enable,
            onChanged: (v) {
              enable = v;
              update();
            },
            title: const Text('Enable reminders'),
            subtitle: Text(
              changedTimes
                  ? 'Your selected times need notification access.'
                  : 'Uses your existing reminder hours.',
            ),
          ),
        if (!food)
          caption(
            'Android can delay notifications. Quiet hours are 22:00 – 07:00.',
          ),
        gap,
        if (d.valid)
          button('Apply selected changes', () async {
            if (commitGate.busy || sending) return;
            try {
              final state = d.prepare(j, uid, reminders: enable);
              if (await durable(state, permissions: enable)) {
                back();
                toast(alarmIssue ?? 'Changes saved. Undo from Care.');
              }
            } on StateError catch (e) {
              toast(e.message);
            }
          }),
        if (!food)
          button('Edit constraints', () => weekEditor(d), secondary: true),
        if (!food)
          button('Regenerate', () {
            if (uid != d.owner) return;
            try {
              final fresh = WeekDraft.build(d.viewOf(j), uid, d.intent);
              back();
              reviewWeek(fresh);
            } on StateError catch (e) {
              toast(e.message);
            }
          }, secondary: true),
        TextButton(
          onPressed: () {
            pendingWeek = null;
            back();
            redraw();
          },
          child: const Text('Cancel'),
        ),
      ];
    });
  }
}
