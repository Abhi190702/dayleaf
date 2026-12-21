part of 'main.dart';

const routeNames = {
  'qwen': 'Qwen3 · On this phone',
  'offline': 'Offline guidance',
};
List<RowData> contextChoices(Journal j) => [
  for (final item in j.products)
    {
      'ref': item['id'],
      'checked': item['reviewed'] == true,
      'updated': item['updated'],
    },
];
List<RowData> historyFor(RowData? thread, List<RowData> approved) {
  final messages = rows(thread?['messages']);
  final result = <RowData>[];
  for (final m in messages.reversed) {
    if (result.length >= 8 ||
        m['interrupted'] == true ||
        m['text'].length > 3000) {
      break;
    }
    final prior = rows(jsonDecode(m['context'] ?? '[]'));
    if (prior.any(
      (fact) =>
          !approved.any((current) => jsonEncode(current) == jsonEncode(fact)),
    )) {
      break;
    }
    result.insert(0, {'role': m['role'], 'text': m['text']});
  }
  while (result.isNotEmpty && result.first['role'] != 'user') {
    result.removeAt(0);
  }
  return result;
}

extension _Ask on _App {
  String get route => data['route'] ?? 'offline';
  RowData? currentThread() =>
      temporary ??
      rows(data['threads'])
          .where((r) => r['id'] == data['activeThread'] && r['route'] == route)
          .firstOrNull;
  RowData thread() {
    final t = currentThread();
    if (t != null) return t;
    final r = {'id': id(), 'route': route, 'messages': [], 'name': 'New chat'};
    data['threads'].add(r);
    data['activeThread'] = r['id'];
    return r;
  }

  void openAsk(String q) {
    nav.currentState!.popUntil((r) => r.isFirst);
    composer.text = q;
    switchTo(4);
  }

  void newChat({bool temp = false}) {
    resetContext();
    localAccess.clear();
    pendingWeek = null;
    composer.clear();
    data.remove('activeThread');
    temporary = temp
        ? <String, dynamic>{
            'messages': [],
            'route': route,
            'name': 'Temporary chat',
          }
        : null;
    save();
  }

  void resetContext() {
    session++;
    stop();
    localAccess.clear();
    declined.clear();
    turns.clear();
    pendingWeek = null;
    publicResult = null;
    noHistory = false;
    chatExpiry?.cancel();
    if (widget.fixture == null) {
      unawaited(localQwen.release().catchError((_) {}));
    }
  }

  void stop() {
    final key = requestId;
    requestId = null;
    sending = false;
    publicSearch.cancel();
    if (key != null) unawaited(localQwen.cancel(key).catchError((_) {}));
  }

  void scrollEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && chatScroll.hasClients) {
      chatScroll.jumpTo(chatScroll.position.maxScrollExtent);
    }
  });
  Future<void> connections() async {
    Future<void> choose(String value) async {
      if (sending ||
          !await confirm(
            routeNames[value]!,
            value == 'qwen'
                ? 'Local generation only. Personal records require separate permission.'
                : 'Search the local library and use checked tools without generation.',
            yes: 'Use this option',
          )) {
        return;
      }
      data['route'] = value;
      data['qwenConfirmed'] = value == 'qwen';
      newChat();
      back();
    }

    await page(
      'On-device AI',
      (update) => [
        caption('Current · ${routeNames[route]}'),
        tile(
          'Offline guidance',
          'Local references, product checks and planning',
          Icons.menu_book_outlined,
          () => choose('offline'),
        ),
        QwenPanel(
          last: data['lastLocalAnswer'],
          use: () => choose('qwen'),
          removed: () {
            if (route == 'qwen') {
              data['route'] = 'offline';
              data['qwenConfirmed'] = false;
              newChat();
            }
          },
        ),
        tile(
          'Personalisation',
          'Memory, records and online lookup',
          Icons.tune,
          personalisation,
        ),
      ],
    );
  }

  Set<String> get allowedGroups => {
    ...localAccess,
    if (temporary == null && !noHistory)
      ...List<String>.from(controls['groups']),
  }..removeAll(declined);
  void records() => page(
    'Use my records',
    (update) => [
      caption(
        'For related questions in this chat. Removing permission clears live context and previews. Nothing here is sent online.',
      ),
      for (final entry in groupDescriptions.entries)
        CheckboxListTile(
          value: allowedGroups.contains(entry.key),
          title: Text(entry.key),
          subtitle: Text(entry.value),
          onChanged: (v) {
            if (v == true) {
              localAccess.add(entry.key);
              declined.remove(entry.key);
            } else {
              localAccess.remove(entry.key);
              declined.add(entry.key);
              stop();
              session++;
              pendingWeek = null;
              turns.clear();
              unawaited(localQwen.release().catchError((_) {}));
            }
            redraw();
            update();
          },
        ),
      SwitchListTile(
        value: noHistory || temporary != null,
        title: const Text('Ignore saved preferences for this chat'),
        onChanged: temporary != null
            ? null
            : (v) {
                resetContext();
                noHistory = v;
                redraw();
                update();
              },
      ),
      tile(
        'Memory on this phone',
        'Review, correct or forget',
        Icons.psychology_outlined,
        personalisation,
      ),
    ],
  );
  void note(String q, String a, {List<int> sources = const []}) {
    composer.clear();
    if (turns.lastOrNull?['calculation'] != true ||
        turns.lastOrNull?['text'] != q) {
      turns.clear();
    }
    final t = thread();
    final messages = t['messages'] as List;
    if (messages.isEmpty) t['name'] = q.substring(0, math.min(q.length, 42));
    messages.addAll([
      {'text': q, 'role': 'user'},
      {
        'text': a,
        'role': 'assistant',
        'sources': sources,
        'route': 'Offline guidance',
      },
    ]);
    save();
    scrollEnd();
  }

  Future<void> send() async {
    final q = composer.text.trim();
    if (q.isEmpty || sending || commitGate.busy) return;
    publicResult = null;
    if (urgent(q)) {
      note(q, library.last.$2, sources: [library.length - 1]);
      return;
    }
    if (utf8.encode(q).length > 1250) {
      toast(
        'Please split that question. Keep every time, amount and exclusion with the relevant request.',
      );
      return;
    }
    final key = id(), target = j, active = session, owner = uid;
    bool current() => j0 == target && session == active && owner == uid;
    final v = norm(q);
    if (RegExp(
      r"don't use my history|do not use my history|ignore my history",
    ).hasMatch(v)) {
      resetContext();
      noHistory = true;
      declined.addAll(groupDescriptions.keys);
      note(
        q,
        'History and saved preferences are off for this chat. Choose any records manually.',
      );
      return;
    }
    if (RegExp(
      'what do you remember|forget |saved memories|मेरी यादें',
    ).hasMatch(v)) {
      if (temporary != null) {
        toast('Leave temporary chat to manage memory.');
        return;
      }
      composer.clear();
      await personalisation();
      return;
    }
    final suggestion = Preference.parse(q);
    if (suggestion != null || v.startsWith('remember ')) {
      if (temporary != null || noHistory) {
        toast('No memory changes in this chat.');
        return;
      }
      if (suggestion == null) {
        toast(
          'No personal fact assumed. Enter the exact preference you want to keep.',
        );
        await personalisation();
        return;
      }
      composer.clear();
      if (controls['learn'] != true) {
        await personalisation();
        return;
      }
      await editMemory(initial: suggestion);
      return;
    }
    if (v.contains('go back to my old routine') || v.contains('undo week')) {
      if (data['receipt'] != null) {
        composer.clear();
        switchTo(1);
        toast('Review Undo week changes in Care.');
      } else {
        toast('No reversible weekly change.');
      }
      return;
    }
    final intent = LocalIntent.detect(q, turns, hasDraft: pendingWeek != null);
    if (intent.sensitive) {
      note(
        q,
        hindi(q)
            ? 'निदान या इलाज के लिए किसी योग्य स्वास्थ्य विशेषज्ञ से बात करें।'
            : 'I can’t diagnose, prescribe or confirm safety. Discuss the exact product and concern with a qualified professional.',
      );
      return;
    }
    if (intent.live) {
      note(
        q,
        'No verified live result. Prices on Shelf are historical entries. Use Shelf → Find products in India to check public brand listings.',
      );
      return;
    }
    final calculation = calculate(q, turns);
    if (calculation != null) {
      turns
        ..clear()
        ..add({'role': 'user', 'text': q, 'tool': true, 'calculation': true});
      note(q, calculation);
      return;
    }
    final missing = intent.groups.difference(allowedGroups);
    if (missing.isNotEmpty) {
      if (missing.intersection(declined).isNotEmpty ||
          !await confirm(
            'Use local records?',
            [
              for (final g in missing) '$g · ${groupDescriptions[g]}',
              'For related questions in this chat only. Calculations stay on this phone.',
            ].join('\n\n'),
            yes: 'Allow for this chat',
          )) {
        if (!current()) return;
        declined.addAll(missing);
        final ids = guideIds(q);
        note(
          q,
          [
            'I cannot verify a personal match without the requested records. You can change access in Use my records.',
            for (final k in ids) library[k].$2,
          ].join('\n'),
          sources: ids,
        );
        return;
      }
      if (!current() || sending) return;
      localAccess.addAll(missing);
    }
    if (!current() || sending) return;
    chatExpiry?.cancel();
    chatExpiry = Timer(const Duration(minutes: 20), () {
      if (mounted && current()) {
        resetContext();
        redraw();
      }
    });
    final history =
        turns.any(
          (m) =>
              m['tool'] == true || m.containsKey('named') || m['topic'] != null,
        )
        ? <RowData>[]
        : historyFor({'messages': turns}, []);
    LocalResult? result;
    final guides = guideIds(q);
    if (intent.targeted) {
      final view = Journal(j.data, clock: j.now)
        ..suppressPreferences = temporary != null || noHistory;
      result = LocalResult.read(intent, view, uid, previous: pendingWeek);
    } else if (guides.isNotEmpty) {
      result = LocalResult(intent);
      result.sources.addAll(guides);
      result.lines.addAll(guides.map((i) => library[i].$2));
    }
    if (result == null && route != 'qwen') {
      note(
        q,
        'No matching offline reference. Try an ingredient, your products or a seven-day plan. Open On-device AI for free-form answers.',
      );
      return;
    }
    final t = thread();
    final messages = t['messages'] as List;
    if (messages.isEmpty) t['name'] = q.substring(0, math.min(q.length, 42));
    t.remove('draft');
    composer.clear();
    final user = <String, dynamic>{'role': 'user', 'text': q};
    final answer = <String, dynamic>{
      'role': 'assistant',
      'text': '',
      'interrupted': true,
    };
    final turn = <String, dynamic>{
      ...user,
      'topic': intent.ingredient,
      if (result != null) 'tool': true,
      if (intent.groups.contains('Shelf')) 'named': namedItems(q, j),
    };
    if (result != null) {
      turns.removeWhere((m) => m['tool'] != true);
      turns.add(turn);
      if (turns.length > 4) turns.removeAt(0);
      if (result.draft != null) {
        pendingWeek = result.draft;
        answer['weekKey'] = result.draft!.key;
      }
      answer.addAll({
        'text': [
          ...result.lines,
          ?result.problem,
          if (result.lines.isEmpty && result.problem == null)
            'Which product or step should I check?',
        ].join('\n\n'),
        'sources': result.sources.toList(),
        'why': result.why.toSet().toList(),
        'cited': result.cited,
        'editor': result.problem != null,
        if (result.marketRole != null) 'marketRole': result.marketRole,
        if (result.marketRole != null && result.priceLimit != null)
          'priceLimit': result.priceLimit,
        'interrupted': false,
        'route': intent.groups.isEmpty
            ? 'Offline reference'
            : 'On this phone · ${intent.groups.join(" · ")}',
      });
    }
    messages.addAll([user, answer]);
    final structured =
        result != null &&
        result.draft != null &&
        result.facts.isNotEmpty &&
        route == 'qwen';
    if (result != null && !structured) {
      await save();
      scrollEnd();
      return;
    }
    requestId = key;
    sending = true;
    redraw();
    scrollEnd();
    bool valid() => current() && requestId == key;
    final base = binding(j);
    try {
      if (structured) {
        final packet = <RowData>[];
        for (final fact in result.facts) {
          if (utf8.encode(jsonEncode([...packet, fact]) + q).length > 1000) {
            continue;
          }
          packet.add(fact);
        }
        if (packet.isEmpty) {
          answer['route'] = 'Checked locally · request too long for selection';
          return;
        }
        for (int attempt = 0; attempt < 2; attempt++) {
          var raw = '';
          await localQwen
              .generate(
                key,
                '${attempt == 0 ? "Choose the most relevant facts." : "Correct the format."} Return only JSON {"facts":["F1"]} with up to three provided reference IDs. Request: $q',
                [],
                jsonEncode(packet),
                (s) {
                  raw = s;
                },
                structured: true,
              )
              .timeout(const Duration(minutes: 6));
          if (!valid() || base != binding(j)) return;
          final selected = result.decodeSet(raw);
          if (selected != null && selected.every(packet.contains)) {
            answer['highlight'] = selected.map((x) => x['summary']).join(' · ');
            break;
          }
        }
        answer['route'] = answer['highlight'] == null
            ? 'Checked locally · no verified Qwen selection'
            : 'Qwen3 · checked here';
      } else {
        final compact = [...history];
        while (compact.isNotEmpty &&
            utf8.encode(q + jsonEncode(compact)).length > 1200) {
          compact.removeRange(0, math.min(compact.length, 2));
        }
        final brief =
            temporary == null &&
            !noHistory &&
            j.activePreferences.any((p) => p.row['kind'] == 'Short answers');
        final prompt =
            '${hindi(q)
                ? "उत्तर हिंदी में दें। "
                : hinglish(q)
                ? "Reply in Hinglish. "
                : ""}${brief ? "Use one sentence. " : ""}$q';
        await localQwen
            .generate(key, prompt, compact, '', (text) {
              if (!valid()) return;
              answer['text'] = text;
              redraw();
              scrollEnd();
            })
            .timeout(const Duration(minutes: 6));
        if (!valid()) return;
        answer['route'] = 'Qwen3 · On this phone';
        if (brief) answer['why'] = ['Saved preference · Short answers'];
        // General turns only. Personal tool exchanges are never replayed.
        if (turns.any(
          (m) =>
              m['topic'] != null || m['tool'] == true || m.containsKey('named'),
        )) {
          turns.clear();
        }
        turns.addAll([turn, answer]);
        while (turns.length > 8) {
          turns.removeRange(0, 2);
        }
      }
      if (valid()) {
        answer['interrupted'] = false;
        if (temporary == null && (!structured || answer['highlight'] != null)) {
          data['lastLocalAnswer'] = j.now().toIso8601String();
        }
      }
    } catch (e) {
      if (valid()) {
        if (e is TimeoutException) {
          unawaited(localQwen.cancel(key).catchError((_) {}));
        }
        if (structured) {
          answer['route'] = 'Offline guidance · Qwen unavailable';
          answer['interrupted'] = false;
        } else {
          answer['error'] = qwenError(switch (e) {
            PlatformException() => e.code,
            PlatformExceptionMessage() => e.code,
            _ => null,
          });
          answer['text'] = '';
        }
      }
    } finally {
      if (valid()) {
        requestId = null;
        sending = false;
        await save();
        scrollEnd();
      }
    }
  }

  void chats() {
    final search = <String, dynamic>{};
    page(
      'Chats',
      (update) => [
        field(search, 'q', 'Search', changed: update),
        button('New temporary chat', () {
          newChat(temp: true);
          back();
        }, secondary: true),
        for (final r in rows(data['threads']).reversed.where(
          (r) =>
              (r['route'] == route || r['readOnly'] == true) &&
              norm(
                r['name'] + rows(r['messages']).map((m) => m['text']).join(' '),
              ).contains(norm(search['q'] ?? '')),
        ))
          tile(
            r['name'],
            '${r["messages"].length} messages',
            Icons.chat_outlined,
            () {
              if (r['readOnly'] == true) {
                page(
                  'Archived chat',
                  (_) => [
                    caption('Local read-only history'),
                    for (final m in rows(r['messages']))
                      panel([SelectableText(m['text'])]),
                  ],
                );
                return;
              }
              resetContext();
              temporary = null;
              localAccess.clear();
              pendingWeek = null;
              data['activeThread'] = r['id'];
              composer.text = r['draft'] ?? '';
              save();
              back();
            },
            trailing: Wrap(
              children: [
                iconBtn('Rename', Icons.edit_outlined, () async {
                  final x = await askText('New name');
                  if (x != null) {
                    r['name'] = x;
                    save();
                  }
                }),
                iconBtn('Delete', Icons.delete_outline, () async {
                  if (await confirm(
                    'Delete this chat?',
                    'This removes the saved conversation from this phone.',
                  )) {
                    data['threads'].remove(r);
                    newChat();
                  }
                }),
              ],
            ),
          ),
        button('Clear all history', () async {
          if (await confirm(
            'Clear all saved chats?',
            'This removes all saved conversations, including archives.',
          )) {
            data['threads'] = [];
            newChat();
          }
        }, secondary: true),
      ],
    );
  }

  Widget askScreen() {
    final messages = rows(currentThread()?['messages']);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text('Ask', style: t.textTheme.headlineLarge),
                ),
              ),
              iconBtn(
                'Memory on this phone',
                Icons.psychology_outlined,
                personalisation,
              ),
              iconBtn('Check online once', Icons.public_outlined, onlineOnce),
              iconBtn('Chats', Icons.history, chats),
              iconBtn('New chat', Icons.add_comment_outlined, newChat),
              profileButton(),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              label: Text(
                '${routeNames[route]}${temporary == null ? "" : " · Temporary"}',
              ),
              avatar: const Icon(Icons.tune, size: 18),
              onPressed: connections,
            ),
          ),
          Expanded(
            child: ListView(
              controller: chatScroll,
              padding: const EdgeInsets.only(bottom: 10),
              children: [
                if (messages.isEmpty) ...[
                  gap,
                  heading(
                    route == 'offline'
                        ? 'Explore your records'
                        : 'What’s on your mind?',
                  ),
                  caption(
                    route == 'offline'
                        ? 'Ask about an ingredient, check your shelf or plan the week. Personal records need permission.'
                        : 'English, हिन्दी or Hinglish. Review access before using records.',
                  ),
                  if (route == 'offline')
                    button('On-device AI', connections, secondary: true),
                  if (composer.text.isEmpty)
                    for (final q
                        in route == 'offline'
                            ? [
                                'Which of my serums contains niacinamide?',
                                'Hair & scalp',
                                'Plan my week of skin care',
                              ]
                            : [
                                'Can you simplify my morning?',
                                'Explain that in Hinglish',
                              ])
                      tile(q, '', Icons.north_west, () {
                        composer.text = q;
                        redraw();
                      }),
                ],
                for (final (i, m) in messages.indexed)
                  panel([
                    if (m['route'] != null) caption(m['route']),
                    if (m['text'] != '')
                      SelectableText(m['text'], style: t.textTheme.bodyLarge),
                    if (m['marketRole'] is String)
                      button(
                        'Compare Indian listings',
                        () => discover(
                          initial: m['marketRole'] == 'Other'
                              ? ''
                              : m['marketRole'],
                          category: m['marketRole'],
                          priceLimit: m['priceLimit'],
                        ),
                        secondary: true,
                      ),
                    if (m['highlight'] != null)
                      caption('Qwen highlighted · ${m["highlight"]}'),
                    if ((m['why'] as List? ?? []).isNotEmpty ||
                        (m['cited'] as List? ?? []).isNotEmpty)
                      ExpansionTile(
                        title: const Text('Why this answer'),
                        children: [
                          for (final s in m['why'] ?? [])
                            ListTile(title: Text(s)),
                          for (final k in (m['cited'] ?? []).toSet())
                            if (j.product(k) != null)
                              tile(
                                titleOf(j.product(k)!),
                                'Open current label',
                                Icons.inventory_2_outlined,
                                () => productDetail(j.product(k)!),
                              ),
                        ],
                      ),
                    if ((m['sources'] as List? ?? []).isNotEmpty)
                      ExpansionTile(
                        title: const Text('Sources'),
                        children: [
                          for (final n in m['sources'])
                            if (n is int && n >= 0 && n < library.length)
                              tile(
                                library[n].$1,
                                '${library[n].$3} · ${reviewedDates[n] ?? "date unknown"}\nChecked 21 Dec 2026',
                                Icons.open_in_new,
                                () => openSource(Uri.parse(library[n].$4)),
                              ),
                        ],
                      ),
                    if (m['weekKey'] != null &&
                        pendingWeek?.key == m['weekKey'])
                      button(
                        'Review seven days',
                        () => reviewWeek(pendingWeek!),
                      ),
                    if (m['editor'] == true)
                      button('Open week editor', () => weekEditor()),
                    if (m['interrupted'] == true && !sending) ...[
                      caption(m['error'] ?? 'Interrupted'),
                      TextButton(
                        onPressed: () {
                          composer.text = messages[i - 1]['text'];
                          redraw();
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                    if (m['role'] == 'assistant')
                      Align(
                        alignment: Alignment.centerRight,
                        child: iconBtn(
                          'Copy',
                          Icons.copy_outlined,
                          () =>
                              Clipboard.setData(ClipboardData(text: m['text'])),
                        ),
                      ),
                  ], tinted: m['role'] == 'user'),
                if (publicResult != null) publicCard(publicResult!),
              ],
            ),
          ),
          if (sending)
            const LinearProgressIndicator(
              semanticsLabel: 'Working on this phone',
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: records,
              icon: const Icon(Icons.tune),
              label: Text('Use my records · ${allowedGroups.length}'),
            ),
          ),
          Row(
            children: [
              if (!sending)
                iconBtn(
                  'Scan printed text',
                  Icons.document_scanner_outlined,
                  () async {
                    final scanned = await scan('label');
                    if (scanned != null &&
                        await confirm(
                          'Review on-device text',
                          scanned,
                          yes: 'Insert text',
                        )) {
                      composer.text = '${composer.text}\n$scanned'.trim();
                      redraw();
                    }
                  },
                ),
              Expanded(
                child: TextField(
                  controller: composer,
                  maxLines: 4,
                  minLines: 1,
                  decoration: InputDecoration(
                    hintText: route == 'offline'
                        ? 'Search offline'
                        : 'Ask anything',
                  ),
                  onChanged: (x) {
                    if (publicResult != null) {
                      publicResult = null;
                      redraw();
                    }
                  },
                ),
              ),
              iconBtn(
                sending ? 'Stop' : 'Send',
                sending ? Icons.stop_circle_outlined : Icons.arrow_upward,
                () {
                  if (sending) {
                    stop();
                    save();
                  } else {
                    send();
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
