part of 'main.dart';

extension _CareFocus on _App {
  Future<void> focusPage() async {
    final form = <String, dynamic>{
      'focus': j.careFocus.toList(),
      'goals': p['goals'],
    };
    await page(
      'Goals & progress',
      (update) => [
        panel([
          Text(j.goalProgress(), style: t.textTheme.bodyLarge),
        ], tinted: true),
        field(
          form,
          'goals',
          'What do you want to work on?',
          hint: 'A simpler wash day, less dryness…',
        ),
        options(form, 'focus', 'Focus areas', goalTags, update, multi: true),
        button('Save goals', () async {
          final next = copy(data);
          final profile = next['profile'];
          profile['goals'] = form['goals'];
          profile['careFocus'] = form['focus'];
          final suggested = Journal(
            copy(next)
              ..['profile'] = {
                ...profile as RowData,
                'careFocus': [],
                'mutedFocus': [],
              },
          ).careFocus;
          profile['mutedFocus'] = suggested
              .where((g) => !form['focus'].contains(g))
              .toList();
          if (await durable(next)) toast('Goals saved');
        }),
        heading('Ideas for your routine'),
        caption(
          'The journal counts completed steps. Use bottle check-ins to record changes in how you feel.',
        ),
        for (final goal in j.careFocus) ...[
          heading(goal),
          for (final role in goalRoles[goal]!)
            tile(
              role,
              j.choices(role, j.today).isEmpty
                  ? 'Check listings or add what you use'
                  : 'Already on Shelf · ${titleOf(j.choices(role, j.today).first)}',
              Icons.spa_outlined,
              () {
                final candidate = j.choices(role, j.today).firstOrNull;
                if (candidate != null) {
                  productDetail(candidate);
                } else {
                  discover(initial: role, category: role);
                }
              },
            ),
        ],
        if (j.enabled.isNotEmpty)
          button('Review a seven-day plan', () => weekEditor()),
        button('Edit routines & custom goals', editProfile, secondary: true),
      ],
    );
  }

  Future<void> bottleReview(RowData item) async {
    final form = <String, dynamic>{
      'goal':
          (item['benefits'] as List? ?? []).firstOrNull ??
          j.careFocus.firstOrNull ??
          'Overall comfort',
    };
    final stamp = j.today;
    await page(
      'Product check-in',
      (update) => [
        heading(titleOf(item)),
        caption(
          'How did you feel today? This records your observation. Other products and habits can also affect it.',
        ),
        options(form, 'goal', 'What are you tracking?', [
          ...goalTags,
          'Overall comfort',
        ], update),
        options(form, 'value', 'Compared with before', [
          'Better',
          'Same',
          'Worse',
          'Unsure',
        ], update),
        button('Save today’s check-in', () async {
          if (form['goal'] == null || form['value'] == null) {
            toast('Choose a focus and a change.');
            return;
          }
          final state = copy(data);
          final record = Journal(state).product(item['id']);
          if (record == null) return;
          final history = rows(record['outcomeLog'] ?? []);
          history.removeWhere(
            (e) => e['goal'] == form['goal'] && e['date'] == stamp,
          );
          history.add({...form, 'date': stamp});
          record['outcomeLog'] = history;
          if (form['value'] == 'Worse') {
            if (!await confirm(
              'Pause suggestions?',
              'This bottle will be held for review. You can review a hold under What you noticed.',
              yes: 'Hold & save',
            )) {
              return;
            }
            record['careHold'] = true;
          }
          if (await durable(state)) back();
        }),
        for (final entry in rows(item['outcomeLog'] ?? []).reversed)
          tile(
            entry['goal'],
            '${entry["date"]} · ${entry["value"]}',
            Icons.history,
            () async {
              if (!await confirm(
                'Remove this check-in?',
                'This will leave any product hold in place.',
              )) {
                return;
              }
              final next = copy(data);
              final r = Journal(next).product(item['id']);
              if (r == null) return;
              r['outcomeLog'].removeWhere(
                (e) => e['goal'] == entry['goal'] && e['date'] == entry['date'],
              );
              if (await durable(next)) back();
            },
          ),
      ],
    );
  }

  List<Widget> replacementWidgets(RowData item) {
    final alternatives = j.alternatives(item);
    final link = listingLink(item['source']);
    final role = item['role'];
    return [
      heading('Refills & alternatives'),
      if (link != null)
        tile(
          'Check the brand listing',
          link.host,
          Icons.open_in_new,
          () => openSource(link),
        ),
      if (alternatives.isEmpty)
        caption('No other reviewed $role in your budget on Shelf.'),
      for (final alternative in alternatives.take(3))
        tile(
          titleOf(alternative),
          [
            'Owned · ${stock(alternative)}',
            ...j.reasons(alternative),
            comparePrice(item, alternative),
          ].join('\n'),
          Icons.swap_horiz,
          () => productDetail(alternative),
        ),
      caption(
        'Same category only. Keep prescribed products separate and check changes with your clinician.',
      ),
      button(
        'Find alternatives in India',
        () => discover(initial: role == 'Other' ? '' : role, category: role),
        secondary: true,
      ),
      heading('What you noticed'),
      caption(j.observations(item)),
      if (item['careHold'] == true)
        button('Review check-in hold', () async {
          if (!await confirm(
            'Clear this hold?',
            'Only clear after reviewing the change. Other reaction and allergy checks stay active.',
            yes: 'Clear hold',
          )) {
            return;
          }
          final state = copy(data);
          Journal(state).product(item['id'])?.remove('careHold');
          await durable(state);
        }, secondary: true),
      button('Product check-in', () => bottleReview(item), secondary: true),
      for (final index in productGuides(item))
        tile(
          library[index].$1,
          '${library[index].$2}\n${library[index].$3}',
          Icons.menu_book_outlined,
          () => openSource(Uri.parse(library[index].$4)),
        ),
    ];
  }
}
