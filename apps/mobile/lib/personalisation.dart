part of 'main.dart';

extension _Personal on _App {
  Future<bool> revise(void Function(RowData) change) async {
    if (temporary != null || commitGate.busy) return false;
    resetContext();
    final next = copy(data);
    final prefs = next['assistant'] as RowData;
    change(prefs);
    prefs['revision']++;
    return durable(next);
  }

  Future<void> editMemory({RowData? old, RowData? initial}) async {
    final owner = uid, active = j;
    final form = <String, dynamic>{
      'scope': 'All',
      'kind': 'Avoid texture',
      ...?initial,
      if (old != null) ...{
        'scope': old['scope'],
        'kind': old['kind'],
        'value': old['value'],
        'week': old['until'] != null,
      },
    };
    await page(
      old == null ? 'Remember this' : 'Correct memory',
      (update) => [
        caption(
          'Review this preference before saving. It cannot remove an allergy, reaction or pause.',
        ),
        options(form, 'kind', 'Preference', memoryKinds, () {
          form.remove('value');
          update();
        }),
        if ((form['kind'] ?? '').endsWith('texture')) ...[
          options(form, 'value', 'Texture', textures, update),
          options(form, 'scope', 'Applies to', scopes, update),
          caption(
            'Only products with a texture you entered will be re-ranked.',
          ),
        ] else if (form['kind'] == 'Preference') ...[
          field(form, 'value', 'Private note · 240 characters', lines: 2),
          caption('For recall only. Free text is never a product instruction.'),
        ] else if (form['kind'] == 'Short answers')
          caption('Ask Qwen to keep general replies to one sentence.'),
        SwitchListTile(
          value: form['week'] == true,
          title: const Text('For seven days only'),
          onChanged: (v) {
            form['week'] = v;
            update();
          },
        ),
        button('Save memory', () async {
          if (active != j0 ||
              uid != owner ||
              controls['learn'] != true ||
              locked) {
            return;
          }
          final kind = form['kind'],
              val = form['kind'] == 'Short answers'
                  ? 'One sentence'
                  : form['value'];
          if (kind == null ||
              val == null ||
              val.length > 240 ||
              form['scope'] == null) {
            toast('Choose a preference and scope first.');
            return;
          }
          final pref = Preference.create(
            uid,
            j.now(),
            kind,
            val,
            scope: kind.endsWith('texture') ? form['scope'] : 'All',
            old: old,
            source: initial == null ? 'editor' : 'ask',
            until: form['week'] == true
                ? j.now().add(const Duration(days: 7))
                : null,
          );
          final conflicting = rows(controls['items']).any(
            (m) =>
                m['value'] == val &&
                m['scope'] == pref.row['scope'] &&
                m['id'] != old?['id'],
          );
          if (conflicting &&
              !await confirm(
                'Replace the existing preference?',
                pref.label,
                yes: 'Replace',
              )) {
            return;
          }
          if (active != j0 || uid != owner) return;
          if (await revise((settings) => putMemory(settings, pref))) {
            back();
            toast('Saved on this phone.');
          }
        }),
      ],
    );
  }

  Future<void> personalisation() async {
    if (temporary != null) {
      toast('Leave temporary chat to manage your saved preferences.');
      return;
    }
    final filter = <String, dynamic>{};
    await page('Personalisation', (update) {
      final c = controls;
      final entries = rows(c['items'])
        ..sort((a, b) => (b['pin'] ? 1 : 0) - (a['pin'] ? 1 : 0));
      Widget setting(String key, String name, String detail) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: c[key] == true,
        title: Text(name),
        subtitle: Text(detail),
        onChanged: (v) async {
          if (v &&
              key == 'learn' &&
              !await confirm(
                'Keep memories on this phone?',
                'Only approved preferences are saved. They are excluded from exports. Losing your key, clearing data, replacing this test build or uninstalling can erase them. Google cannot restore them.',
                yes: 'Enable memory',
              )) {
            return;
          }
          await revise((s) => s[key] = v);
        },
      );
      return [
        heading('Memory on this phone'),
        caption(
          'Only this profile · ${entries.length} saved. Your journal, visible chats and saved preferences are separate.',
        ),
        setting(
          'learn',
          'Save new memories',
          'You confirm each fact before it is kept.',
        ),
        setting(
          'use',
          'Use saved memories',
          'Apply active preferences to rankings and general reply length.',
        ),
        if (c['learn'] == true) button('Remember this', () => editMemory()),
        if (entries.isNotEmpty) ...[
          field(filter, 'q', 'Find a memory', changed: update),
          for (final m in entries)
            if (norm(
              Preference.read(m, uid).label,
            ).contains(norm(filter['q'] ?? '')))
              panel([
                Text(
                  Preference.read(m, uid).label,
                  style: t.textTheme.titleMedium,
                ),
                caption(
                  '${m["source"]} · ${m["status"]} · ${m["updated"].substring(0, 10)}${m["until"] == null ? "" : " · until ${m["until"].substring(0, 10)}"}',
                ),
                if (!Preference.read(m, uid).active(j.now()))
                  caption('Inactive · edit to review or renew.'),
                Wrap(
                  children: [
                    if (c['learn'] == true)
                      TextButton(
                        onPressed: () => editMemory(old: m),
                        child: Text(
                          m['status'] == 'review' ? 'Review' : 'Edit',
                        ),
                      ),
                    for (final action in [
                      'pin',
                      if (m['status'] != 'review') 'pause',
                    ])
                      TextButton(
                        onPressed: () => revise((settings) {
                          final r = rows(
                            settings['items'],
                          ).singleWhere((x) => x['id'] == m['id']);
                          if (action == 'pin') {
                            r['pin'] = !r['pin'];
                          } else {
                            r['status'] = r['status'] == 'paused'
                                ? 'confirmed'
                                : 'paused';
                          }
                          r['rev']++;
                          r['updated'] = j.now().toUtc().toIso8601String();
                        }),
                        child: Text(
                          action == 'pin'
                              ? (m['pin'] ? 'Unpin' : 'Pin')
                              : (m['status'] == 'paused' ? 'Resume' : 'Pause'),
                        ),
                      ),
                    TextButton(
                      onPressed: () async {
                        if (await confirm(
                          'Forget this preference?',
                          'Future suggestions stop using it. Journal reactions and visible transcripts remain. You can delete transcripts in Chats.',
                          yes: 'Forget',
                        )) {
                          await revise(
                            (settings) => settings['items'].removeWhere(
                              (x) => x['id'] == m['id'],
                            ),
                          );
                        }
                      },
                      child: Text(
                        m['status'] == 'review' ? 'Reject' : 'Forget this',
                      ),
                    ),
                  ],
                ),
              ]),
        ],
        for (final text in c['legacyReview'] ?? [])
          caption('Inactive legacy note · $text'),
        if (entries.isNotEmpty || c['legacyReview'] != null)
          button('Clear all memories', () async {
            if (await confirm(
              'Clear all memories?',
              'Chat text and ordinary journal records remain. This cannot be undone.',
              yes: 'Clear',
            )) {
              await revise((s) {
                s['items'] = [];
                s.remove('legacyReview');
              });
            }
          }, secondary: true),
        heading('Permissions'),
        setting(
          'online',
          'Online lookup',
          'Review reference or brand searches before any lookup. Each search requires approval.',
        ),
        caption(
          'Allow relevant records across chats. Off means Ask will request access for one chat. Temporary chats always start empty.',
        ),
        for (final g in groupDescriptions.entries)
          CheckboxListTile(
            value: c['groups'].contains(g.key),
            title: Text(g.key),
            subtitle: Text(g.value),
            onChanged: (v) => revise((s) {
              s['groups'].remove(g.key);
              if (v == true) s['groups'].add(g.key);
            }),
          ),
        button('New temporary chat', () {
          newChat(temp: true);
          nav.currentState!.popUntil((r) => r.isFirst);
          switchTo(4);
        }, secondary: true),
      ];
    });
  }

  Future<void> openSource(Uri url) async {
    if (!await confirm(
      'Open the source in your browser?',
      'Your browser will connect to ${url.host} and can keep history. No journal fields are added.',
      yes: 'Open source',
    )) {
      return;
    }
    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        toast('No browser available.');
      }
    } catch (_) {
      toast('Could not open this source.');
    }
  }

  Future<void> onlineOnce() async {
    if (sending) return;
    final q = composer.text;
    if (urgent(q)) {
      note(q, library.last.$2, sources: [library.length - 1]);
      return;
    }
    if (LocalIntent.detect(q, []).sensitive) {
      toast('Please ask a qualified professional about this.');
      return;
    }
    if (controls['online'] != true) {
      toast('Enable Online lookup in Personalisation first.');
      await personalisation();
      return;
    }
    final target = j, owner = uid, active = session;
    final fields = <String, dynamic>{'term': suggestTopic(q)};
    LookupReview? approval;
    bool kept = false;
    await page('Check online once', (update) {
      final term = fields['term'] as String?;
      final proposal = term == null
          ? null
          : LookupReview(term, owner, active, j.now());
      return [
        caption(
          'Choose one public topic. Nothing is sent while editing. English sources only.',
        ),
        DropdownButtonFormField<String>(
          initialValue: term,
          decoration: const InputDecoration(labelText: 'Public terms'),
          isExpanded: true,
          items: [
            for (final k in publicTopics.keys)
              DropdownMenuItem(value: k, child: Text(k)),
          ],
          onChanged: (v) {
            fields['term'] = v;
            update();
          },
        ),
        if (proposal != null) ...[
          gap,
          panel([
            Text(proposal.url.host, style: t.textTheme.titleMedium),
            caption(
              '${proposal.health ? "Health topic summary" : "General encyclopedia extract"} · English · one HTTPS request',
            ),
            SelectableText(proposal.url.toString()),
          ]),
          caption(
            'The site sees this public interest, your IP and normal connection details. No chat, profile, identity token or shelf data. Results stay in this session.',
          ),
          button('Search once', () {
            approval = proposal;
            back();
          }),
        ],
        button('Keep offline', () {
          kept = true;
          back();
        }, secondary: true),
        TextButton(onPressed: back, child: const Text('Cancel')),
      ];
    });
    if (target != j0 || active != session || locked) return;
    if (kept) {
      await send();
      return;
    }
    if (approval == null) return;
    final key = id();
    requestId = key;
    sending = true;
    publicResult = null;
    redraw();
    try {
      final answer = await publicSearch.once(
        approval!,
        owner: uid,
        session: session,
        term: fields['term'],
        enabled: controls['online'] == true,
        approved: true,
      );
      if (target != j0 ||
          active != session ||
          requestId != key ||
          controls['online'] != true) {
        return;
      }
      publicResult = answer;
      composer.clear();
      scrollEnd();
    } catch (_) {
      if (requestId == key) {
        toast(
          'No verified public result. Keep this question offline or try another topic.',
        );
      }
    } finally {
      if (requestId == key) {
        requestId = null;
        sending = false;
        redraw();
      }
    }
  }

  Widget localFit(PublicResult r) {
    if (![
      'niacinamide',
      'nicotinamide',
      'sun exposure',
      'hair loss',
      'dandruff',
      'acne',
    ].contains(norm(r.title))) {
      return const SizedBox.shrink();
    }
    const groups = {'Shelf', 'Profile'};
    if (!allowedGroups.containsAll(groups)) {
      return TextButton(
        onPressed: () async {
          if (await confirm(
                'Check fit on this phone?',
                'Use your Shelf and Profile for related questions in this chat only. No more internet requests.',
                yes: 'Allow for this chat',
              ) &&
              mounted &&
              publicResult == r) {
            localAccess.addAll(groups);
            declined.removeAll(groups);
            redraw();
          }
        },
        child: const Text('Check against my shelf'),
      );
    }
    final v = Journal(j.data, clock: j.now)
      ..suppressPreferences = temporary != null || noHistory;
    final label = norm(r.title);
    final ingredient = label == 'nicotinamide' || label == 'niacinamide'
        ? 'niacinamide'
        : null;
    final role = ingredient != null
        ? null
        : switch (label) {
            'hair loss' || 'dandruff' => 'Shampoo',
            'sun exposure' => 'Sunscreen',
            _ => 'Cleanser',
          };
    final products = v.products.where((p) => role == null || p['role'] == role);
    final ranked = v.rankOwned(
      v.today,
      role: role,
      ingredient: ingredient,
      budget: number(v.p['budget']),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        small,
        Text(
          'Checked on this phone · ${ingredient ?? role}',
          style: t.textTheme.titleMedium,
        ),
        caption(
          '${products.length} local entries checked against your labels, exclusions and budget. The public source has no information about these bottles.',
        ),
        if (ranked.isEmpty)
          caption('No eligible reviewed match. Check the exact label.'),
        for (final item in ranked.take(2))
          tile(
            titleOf(item),
            [
              if (ingredient != null) 'Listed on your label',
              'Owned',
              ...v.reasons(item),
            ].join(' · '),
            Icons.inventory_2_outlined,
            () => productDetail(item),
          ),
        for (final p in products.where((p) => !ranked.contains(p)).take(2))
          caption(
            '${titleOf(p)} · ${v.fitIssue(p, v.today, ingredient: ingredient, budget: number(v.p['budget'])) ?? "Check label"}',
          ),
      ],
    );
  }

  Widget publicCard(PublicResult r) => panel([
    caption('Checked online · ${r.source}'),
    Text(r.title, style: t.textTheme.titleLarge),
    small,
    SelectableText(r.excerpt),
    caption(
      'Publication date unknown · checked ${r.checked.toLocal().toString().split(".").first}',
    ),
    caption(
      'General information. Check the exact label. No product, price or safety verified.',
    ),
    TextButton(
      onPressed: () => openSource(r.url),
      child: const Text('Open source'),
    ),
    localFit(r),
    TextButton(
      onPressed: () {
        publicResult = null;
        redraw();
      },
      child: const Text('Dismiss'),
    ),
  ]);

  Widget outcomeButtons(RowData? r) {
    final previous = rows(
      data['outcomes'],
    ).where((e) => e['item'] == r?['id']).lastOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          children: [
            for (final value
                in r == null
                    ? ['Routine too long', 'Unsure', 'Skip']
                    : [
                        'Worked for me',
                        'Too heavy',
                        'Too expensive',
                        'Uncomfortable',
                        'Unsure',
                      ])
              ActionChip(
                label: Text(value),
                onPressed: () async {
                  if (value == 'Uncomfortable' &&
                      !await confirm(
                        'Hold this product?',
                        'It will be excluded from suggestions until you review it. This does not identify the cause.',
                        yes: 'Hold',
                      )) {
                    return;
                  }
                  final state = copy(data);
                  final product = rows(
                    state['products'],
                  ).where((p) => p['id'] == r?['id']).firstOrNull;
                  final event = <String, dynamic>{
                    'id': id(),
                    'item': r?['id'],
                    'date': j.today,
                    'value': value,
                    'source': r == null ? 'Progress' : 'Shelf',
                    'revision': j.revision,
                    'prior': r?['experience'],
                    'variant': r?['variant'],
                  };
                  (state['outcomes'] ??= []).add(event);
                  if (product != null) {
                    product['experience'] = value;
                    if (value == 'Uncomfortable') {
                      product['hold'] = event['id'];
                    }
                  }
                  if (await durable(state)) toast('Feedback recorded.');
                },
              ),
          ],
        ),
        if (previous != null) ...[
          caption('${previous["value"]} · ${previous["date"]}'),
          Wrap(
            children: [
              TextButton(
                onPressed: () async {
                  final text = await askText(
                    'Edit feedback note',
                    initial: previous['note'],
                  );
                  if (text != null) {
                    previous['note'] = text;
                    await save();
                  }
                },
                child: const Text('Edit note'),
              ),
              TextButton(
                onPressed: () async {
                  if (!await confirm(
                    'Undo latest feedback?',
                    'This removes this check-in. Any separate reaction or allergy remains.',
                    yes: 'Undo',
                  )) {
                    return;
                  }
                  final state = copy(data);
                  state['outcomes'].removeWhere(
                    (x) => x['id'] == previous['id'],
                  );
                  final product = rows(
                    state['products'],
                  ).where((p) => p['id'] == r?['id']).firstOrNull;
                  if (product != null) {
                    product['experience'] = previous['prior'];
                    if (product['hold'] == previous['id']) {
                      product.remove('hold');
                    }
                  }
                  await durable(state);
                },
                child: const Text('Undo feedback'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> trendWidgets() {
    final totals = j.trends(7);
    return [
      ExpansionTile(
        title: const Text('Patterns and feedback'),
        children: [
          for (final a in [totals, j.trends(30)])
            ListTile(
              title: Text(
                '${a["days"]} days · ${a["eligible"]} with scheduled steps',
              ),
              subtitle: Text(
                '${a["done"]}/${a["total"]} steps · ${a["minutes"]} scheduled min · ${a["feedback"]} product reports\n${a["observed"]} days checked in · ${a["missing"]} missing. Missing days are unknown.',
              ),
            ),
          outcomeButtons(null),
        ],
      ),
      if (totals['long'] >= 2 &&
          data['silence'] != true &&
          data['dismissed'] != j.today)
        panel([
          Text(
            'You marked ${totals["long"]} days as too long. Review a shorter plan?',
          ),
          button('Preview a change', () => weekEditor()),
          TextButton(
            onPressed: () {
              data['dismissed'] = j.today;
              save();
            },
            child: const Text('Dismiss'),
          ),
          TextButton(
            onPressed: () {
              data['silence'] = true;
              save();
            },
            child: const Text('Stop suggesting'),
          ),
        ]),
    ];
  }
}
