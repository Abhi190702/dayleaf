part of 'main.dart';

class Botanical extends CustomPainter {
  const Botanical();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 300, size.height / 240);
    final paint = Paint()..color = const Color(0xffdfece0);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(48, 8, 204, 220),
        topLeft: const Radius.circular(102),
        topRight: const Radius.circular(102),
        bottomLeft: const Radius.circular(12),
        bottomRight: const Radius.circular(12),
      ),
      paint,
    );
    paint.color = const Color(0xffdf916c);
    canvas.drawCircle(const Offset(116, 78), 26, paint);
    paint.color = const Color(0xffb5d1b9);
    canvas.drawPath(
      Path()
        ..moveTo(48, 162)
        ..quadraticBezierTo(118, 108, 252, 192)
        ..lineTo(252, 216)
        ..quadraticBezierTo(252, 228, 240, 228)
        ..lineTo(60, 228)
        ..quadraticBezierTo(48, 228, 48, 216)
        ..close(),
      paint,
    );
    paint.color = const Color(0xff80aa91);
    canvas.drawPath(
      Path()
        ..moveTo(252, 142)
        ..quadraticBezierTo(188, 144, 66, 228)
        ..lineTo(240, 228)
        ..quadraticBezierTo(252, 228, 252, 216)
        ..close(),
      paint,
    );
    paint.color = green;
    canvas.drawPath(
      Path()
        ..moveTo(148, 229)
        ..quadraticBezierTo(75, 217, 76, 130)
        ..quadraticBezierTo(152, 140, 148, 229)
        ..moveTo(151, 188)
        ..quadraticBezierTo(129, 98, 217, 68)
        ..quadraticBezierTo(222, 161, 151, 188),
      paint,
    );
    paint
      ..color = cream
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(144, 228)
        ..quadraticBezierTo(135, 187, 94, 152)
        ..moveTo(151, 228)
        ..quadraticBezierTo(153, 151, 198, 96),
      paint,
    );
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

extension _Setup on _App {
  Widget welcome() => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (c, b) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, b.maxHeight - 48),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.spa_outlined, color: colors.primary),
                    const SizedBox(width: 8),
                    Text('Dayleaf', style: t.textTheme.titleLarge),
                  ],
                ),
                Column(
                  children: [
                    gap,
                    const CustomPaint(
                      size: Size(280, 224),
                      painter: Botanical(),
                    ),
                    gap,
                    Text(
                      'Build a routine that fits your day',
                      textAlign: TextAlign.center,
                      style: t.textTheme.headlineLarge,
                    ),
                    gap,
                    Text(
                      'Your care, your products and your progress.\nSaved on this phone.',
                      textAlign: TextAlign.center,
                      style: t.textTheme.bodyLarge,
                    ),
                  ],
                ),
                Column(
                  children: [
                    gap,
                    if (google) button('Continue with Google', login),
                    button(
                      'Use on this phone',
                      () => login(guest: true),
                      secondary: google,
                    ),
                    if (!google)
                      TextButton(
                        onPressed: login,
                        child: const Text('Why is Google sign-in unavailable?'),
                      ),
                    gap,
                    caption('No account needed for offline tracking.'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  List<Widget> questions(String section, RowData v, VoidCallback edit) {
    Widget multi(String k, String q, List<String> choices) =>
        options(v, k, q, choices, edit, multi: true);
    Widget one(String k, String q, List<String> choices) =>
        options(v, k, q, [...choices, 'Not sure'], edit);
    Widget text(String k, String label, [String? hint]) =>
        field(v, k, label, hint: hint, changed: edit);
    Widget numInput(String k, String label) =>
        field(v, k, label, type: TextInputType.number, changed: edit);
    final chosen = List<String>.from(v['modules']);
    switch (section) {
      case 'What matters most?':
        return [
          caption(
            'Pick only what you want to see. You can change this anytime.',
          ),
          text('name', 'What should we call you?'),
          multi('modules', 'I want to track', [
            ...modules,
            ...List<String>.from(v['custom'] ?? []),
          ]),
          TextButton.icon(
            onPressed: () async {
              final name = await askText('New care category');
              if (name != null &&
                  !modules.contains(name) &&
                  !(v['custom'] ?? []).contains(name)) {
                (v['custom'] ??= []).add(name);
                v['modules'].add(name);
                edit();
              }
            },
            icon: const Icon(Icons.add),
            label: const Text('Custom category'),
          ),
          if (chosen.isNotEmpty)
            options(
              v,
              'priorities',
              'Which come first? Choose up to two',
              chosen,
              edit,
              multi: true,
              max: 2,
            ),
          text('goals', 'A goal for this week', 'Keep mornings simple'),
        ];
      case 'Skin':
        return [
          one('skin', 'How does your skin usually feel?', [
            'Dry',
            'Oily',
            'Combination',
            'Balanced',
          ]),
          multi('skinConcerns', 'What do you notice?', [
            'Dryness',
            'Oiliness',
            'Breakouts',
            'Uneven tone',
            'Sensitivity',
            'Irritation',
          ]),
          text('routine', 'Current routine'),
          text('skinNotes', 'Sensitivity or past reactions'),
        ];
      case 'Hair':
        return [
          one('pattern', 'Your natural pattern', [
            'Straight',
            'Wavy',
            'Curly',
            'Coily',
          ]),
          one('thickness', 'Strand thickness', ['Fine', 'Medium', 'Coarse']),
          one('density', 'Density', ['Low', 'Medium', 'High']),
          one('porosity', 'Porosity', ['Low', 'Medium', 'High']),
          multi('scalp', 'How does your scalp feel?', [
            'Comfortable',
            'Sensitive',
            'Dry',
            'Oily',
            'Flaky',
          ]),
          multi('hairConcerns', 'Lengths and styling', [
            'Breakage',
            'Shedding',
            'Dryness',
            'Frizz',
            'Heat styling',
            'Chemical treatments',
          ]),
          multi('wash', 'Wash days', week),
          text('hairNotes', 'Hair goals, styling and wash frequency'),
        ];
      case 'Body':
        return [
          text('area', 'Area to focus on', 'Hands'),
          multi('bodyConcerns', 'What matters to you?', [
            'Dryness',
            'Sensitivity',
            'Friction',
            'Shaving',
            'Shower care',
          ]),
          text('bodyNotes', 'Other concerns and preferences'),
        ];
      case 'Food':
        return [
          one('diet', 'Food preferences', [
            'Vegetarian',
            'Vegan',
            'Omnivore',
            'Prefer not to say',
          ]),
          text('cuisine', 'Favourite cuisines'),
          text('foodAllergies', 'Food allergies, comma separated'),
          text('exclude', 'Foods to leave out'),
          numInput('cook', 'Prep time per meal (min)'),
          numInput('foodBudget', 'Weekly food budget'),
          caption(
            'Always check ingredients and packaging for allergens. Matching uses names and a limited set of aliases.',
          ),
        ];
      case 'Daily habits':
        return [
          if (chosen.contains('Water'))
            numInput('water', 'Your water goal in ml'),
          if (chosen.contains('Sleep'))
            text('bedtime', 'Preferred bedtime', '22:30'),
          if (chosen.contains('Activity'))
            text('activity', 'Favourite activity'),
          if (chosen.contains('Habits')) text('habit', 'Name a habit'),
        ];
      case 'Your shelf':
        return [
          caption(
            'Add what you already use. A name and category are enough to start.',
          ),
          for (final r in j.products) productTile(r),
          button('Add a product', () => productForm(), secondary: true),
          button('Import a typed routine', importRoutine, secondary: true),
        ];
      default:
        return [
          if (chosen.any(['Skin', 'Hair', 'Body'].contains)) ...[
            text(
              'allergies',
              'Known contact allergies',
              'Separate with commas',
            ),
            text('avoid', 'Ingredients to avoid', 'Fragrance, …'),
            text('reactions', 'Past reactions'),
          ],
          ...periods.map((slot) => numInput(slot, '$slot minutes')),
          multi('days', 'Usual routine days', week),
          numInput('budget', 'Budget per product'),
          one('currency', 'Currency', ['INR', 'USD', 'EUR', 'GBP']),
          text('locale', 'Region or locale', 'en-IN'),
          one('units', 'Units', ['Metric', 'US']),
          text('notes', 'Other priorities or notes'),
          caption('You can switch on reminders from your profile.'),
        ];
    }
  }

  List<String> phases(RowData v) => [
    'What matters most?',
    for (final x in ['Skin', 'Hair', 'Body', 'Food'])
      if (v['modules'].contains(x)) x,
    if (['Water', 'Sleep', 'Activity', 'Habits'].any(v['modules'].contains))
      'Daily habits',
    'Your shelf',
    'Your day',
    'Your first week',
  ];
  bool validProfile(RowData v) {
    for (final k in [...periods, 'cook', 'budget', 'water', 'foodBudget']) {
      if (v[k] != null && (int.tryParse(v[k]) == null || int.parse(v[k]) < 0)) {
        toast('Enter whole numbers of zero or more for $k.');
        return false;
      }
    }
    v['priorities'] = List<String>.from(v['priorities'] ?? [])
      ..removeWhere((x) => !v['modules'].contains(x));
    return true;
  }

  void completeSetup() {
    data['ready'] = true;
    data['setup'] = 0;
    p['updated'] = j.today;
    save();
  }

  Widget setup() {
    final steps = phases(p);
    final index = math.min((data['setup'] ?? 0) as int, steps.length - 1),
        title = steps[index];
    final last = index == steps.length - 1;
    void move(int n) {
      data['setup'] = n;
      cursor.jumpTo(0);
      save();
    }

    final proposal = last ? j.propose() : <RowData>[];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  iconBtn(
                    'Back',
                    Icons.arrow_back_rounded,
                    () => index == 0 ? leave() : move(index - 1),
                  ),
                  Expanded(
                    child: LinearProgressIndicator(
                      borderRadius: BorderRadius.circular(6),
                      value: (index + 1) / steps.length,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(child: Text('${index + 1} / ${steps.length}')),
                  Flexible(
                    flex: 3,
                    child: TextButton(
                      onPressed: completeSetup,
                      child: const Text('Skip setup'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: cursor,
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 36),
                children: [
                  Text(title, style: t.textTheme.headlineLarge),
                  gap,
                  if (last) ...[
                    caption(
                      'Starting ${DateFormat.MMMd().format(j.now())} · based on your answers and reviewed labels. No purchase needed.',
                    ),
                    ...planCards(proposal),
                    button(
                      'Edit this plan',
                      () => preview(proposal, initial: true),
                      secondary: true,
                    ),
                    button('Ask about this', () {
                      completeSetup();
                      openAsk('How could I simplify my first week?');
                    }, secondary: true),
                  ] else
                    ...questions(title, p, save),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 10),
              child: Column(
                children: [
                  button(last ? 'Use this plan' : 'Continue', () async {
                    if (!validProfile(p)) return;
                    if (last) {
                      if (await apply(proposal, j.today)) completeSetup();
                    } else {
                      move(index + 1);
                    }
                  }),
                  if (!last)
                    TextButton(
                      onPressed: () => move(index + 1),
                      child: const Text('Tell me later'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> editProfile() async {
    final v = copy(p);
    await page(
      'Make it yours',
      (edit) => [
        for (final s in phases(v).where(
          (x) => x != 'Your shelf' && x != 'Your first week',
        )) ...[heading(s), ...questions(s, v, edit)],
        button('Save & review changes', () async {
          if (!validProfile(v)) return;
          v['updated'] = j.today;
          data['profile'] = v;
          dept = null;
          filter = 'All';
          await save();
          await alarms();
          back();
          preview(j.propose(start: day(offset(j.now(), 1))));
        }),
      ],
    );
  }
}
