import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:local_auth/local_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'domain.dart';
import 'vault.dart';
import 'library.dart';
import 'week.dart';
import 'local_tools.dart';
import 'lookup.dart';
import 'calculations.dart';
import 'india_catalog.dart';
part 'discover.dart';
part 'care_focus.dart';

part 'week_ui.dart';
part 'personalisation.dart';
part 'setup.dart';
part 'shelf.dart';
part 'care.dart';
part 'review.dart';
part 'settings.dart';
part 'ask.dart';
part 'qwen.dart';

const device = MethodChannel('dayleaf/device');
bool google = false;
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    await Firebase.app().setAutomaticDataCollectionEnabled(false);
    await GoogleSignIn.instance.initialize();
    google = true;
  } catch (_) {}
  runApp(const Dayleaf());
}

const green = Color(0xff215c49),
    ink = Color(0xff202c28),
    sage = Color(0xffe5efe8),
    cream = Color(0xfffaf9f5),
    clay = Color(0xffae5536);
ThemeData theme(bool dark) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: green,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: dark ? const Color(0xffa1d8bb) : green,
        onPrimary: dark ? ink : Colors.white,
        surface: dark ? const Color(0xff13201d) : cream,
        onSurface: dark ? cream : ink,
        primaryContainer: dark ? const Color(0xff28453a) : sage,
        onPrimaryContainer: dark ? cream : green,
      );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    textTheme: base.textTheme.copyWith(
      headlineLarge: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 34,
        letterSpacing: -1.3,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 21,
        fontWeight: FontWeight.w600,
        letterSpacing: -.5,
        color: scheme.onSurface,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 74,
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primaryContainer,
    ),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: scheme.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

const icons = {
  'Skin': Icons.water_drop_outlined,
  'Hair': Icons.waves_rounded,
  'Body': Icons.spa_outlined,
  'Food': Icons.restaurant_outlined,
  'Water': Icons.water_outlined,
  'Activity': Icons.directions_walk_rounded,
  'Sleep': Icons.bedtime_outlined,
  'Habits': Icons.check_circle_outline,
};
const gap = SizedBox(height: 16), small = SizedBox(height: 8);
final messenger = GlobalKey<ScaffoldMessengerState>();
final nav = GlobalKey<NavigatorState>();
void toast(String s, {VoidCallback? undo}) {
  messenger.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(s),
        action: undo == null
            ? null
            : SnackBarAction(label: 'Undo', onPressed: undo),
      ),
    );
}

Widget iconBtn(String tip, IconData icon, VoidCallback tap) =>
    IconButton(tooltip: tip, onPressed: tap, icon: Icon(icon));
Widget button(String title, VoidCallback tap, {bool secondary = false}) =>
    Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        width: double.infinity,
        child: secondary
            ? OutlinedButton(
                onPressed: tap,
                child: Text(title, textAlign: TextAlign.center),
              )
            : FilledButton(
                onPressed: tap,
                child: Text(title, textAlign: TextAlign.center),
              ),
      ),
    );
Widget tile(
  String name,
  String sub,
  IconData icon,
  VoidCallback tap, {
  Widget? trailing,
  Widget? leading,
}) => ListTile(
  leading: leading ?? Icon(icon),
  title: Text(name),
  subtitle: sub.isEmpty ? null : Text(sub),
  trailing: trailing ?? const Icon(Icons.chevron_right_rounded),
  onTap: tap,
);
Widget field(
  RowData v,
  String key,
  String title, {
  String? hint,
  int lines = 1,
  bool secret = false,
  VoidCallback? changed,
  TextInputType? type,
}) => Padding(
  padding: const EdgeInsets.only(top: 14),
  child: Semantics(
    identifier: 'field-$key',
    child: TextFormField(
      key: ValueKey('$key-${identityHashCode(v)}'),
      initialValue: v[key]?.toString(),
      keyboardType: type,
      maxLines: lines,
      obscureText: secret,
      autocorrect: !secret,
      decoration: InputDecoration(
        labelText: title,
        hintText: hint,
        alignLabelWithHint: lines > 1,
      ),
      onChanged: (x) {
        if (x.trim().isEmpty) {
          v.remove(key);
        } else {
          v[key] = secret ? x : x.trim();
        }
        changed?.call();
      },
    ),
  ),
);
Widget options(
  RowData v,
  String key,
  String title,
  List<String> values,
  VoidCallback refresh, {
  bool multi = false,
  int max = 100,
}) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    gap,
    Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
    ),
    small,
    Wrap(
      spacing: 8,
      runSpacing: 2,
      children: [
        for (final x in values)
          FilterChip(
            label: Text(x),
            selected: multi ? (v[key] ?? []).contains(x) : v[key] == x,
            onSelected: (yes) {
              if (multi) {
                final a = List.of(v[key] ?? []);
                if (!yes) {
                  a.remove(x);
                } else if (a.length < max) {
                  a.add(x);
                } else {
                  toast('Choose up to $max');
                  return;
                }
                v[key] = a;
              } else if (yes) {
                v[key] = x;
              } else {
                v.remove(key);
              }
              refresh();
            },
          ),
      ],
    ),
  ],
);
Future<bool> confirm(
  String title,
  String body, {
  String yes = 'Continue',
}) async =>
    await showDialog<bool>(
      context: nav.currentContext!,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;
Future<String?> askText(
  String title, {
  bool secret = false,
  String? initial,
  String? helper,
}) async {
  final v = <String, dynamic>{'text': initial};
  return showDialog<String>(
    context: nav.currentContext!,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (helper != null) Text(helper),
            field(
              v,
              'text',
              secret ? 'Password' : 'Enter text',
              secret: secret,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, v['text']),
          child: const Text('Continue'),
        ),
      ],
    ),
  );
}

Future<String?> readActiveProfile() => secure.read(key: 'active');

class Dayleaf extends StatefulWidget {
  const Dayleaf({super.key, this.fixture, this.readActive = readActiveProfile});
  final Future<String?> Function() readActive;
  final Journal? fixture;
  @override
  State<Dayleaf> createState() => _App();
}

class _App extends State<Dayleaf> with WidgetsBindingObserver {
  final commitGate = CommitGate();
  WeekDraft? pendingWeek;
  String? alarmIssue;
  Vault? vault;
  Journal? j0;
  Journal get j => j0!;
  RowData get data => j.data;
  RowData get p => j.p;
  String uid = 'guest';
  bool loading = true, locked = false, authenticating = false;
  int tab = 0;
  DateTime date = DateTime.now();
  String query = '', filter = 'All', sort = 'Name', period = '';
  int span = 7;
  DateTime? endOfReview;
  String? dept, focusProduct;
  final refresh = ValueNotifier(0);
  final composer = TextEditingController();
  final chatScroll = ScrollController();
  final publicSearch = PublicSearch();
  final declined = <String>{};
  bool noHistory = false;
  List<RowData> turns = [];
  PublicResult? publicResult;
  int session = 0;
  Timer? chatExpiry;
  RowData get controls =>
      data['assistant'] ??= migrateOwner(fresh(), uid, j.now())['assistant'];
  RowData? temporary;
  bool sending = false;
  String? requestId;

  final localAccess = <String>{};
  final cursor = ScrollController();
  Timer? ticker;
  ThemeData get t => Theme.of(nav.currentContext!);
  ColorScheme get colors => t.colorScheme;
  String get currency => p['currency'] ?? 'INR';
  String get selected => day(date);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.fixture != null) {
      j0 = widget.fixture;
      date = j.now();
      loading = false;
      tab = data['tab'] ?? 0;
    } else {
      unawaited(begin());
    }
    ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && j0 != null) redraw();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker?.cancel();
    publicSearch.cancel();
    chatExpiry?.cancel();
    composer.dispose();
    chatScroll.dispose();
    cursor.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && j0 != null && !commitGate.busy) {
      unawaited(alarms());
    }
    if (state == AppLifecycleState.paused && j0 != null && sending) {
      stop();
      save();
    }
    if (state == AppLifecycleState.paused &&
        j0 != null &&
        data['lock'] == true &&
        !authenticating) {
      resetContext();
      temporary = null;
      composer.clear();
      nav.currentState?.popUntil((r) => r.isFirst);
      locked = true;
      redraw();
    }
  }

  void redraw() {
    if (!mounted) return;
    setState(() {});
    refresh.value++;
  }

  Future<void> save() async {
    redraw();
    if (vault == null || commitGate.busy) return;
    try {
      await vault!.save(data);
    } catch (_) {
      toast('Changes could not be saved. Check device storage.');
    }
  }

  Future<void> begin() async {
    try {
      final who = await widget.readActive().timeout(
        const Duration(seconds: 15),
      );
      if (who == 'guest' ||
          (google &&
              who != null &&
              FirebaseAuth.instance.currentUser?.uid == who)) {
        await openProfile(who!);
        return;
      }
    } catch (_) {
      toast('Unable to open saved profile. Unlock this phone and try again.');
    }
    loading = false;
    redraw();
  }

  Future<void> openProfile(String who, {RowData? transfer}) async {
    final v = Vault(who);
    final stored = await v.load();
    if (stored == null && transfer != null) {
      transfer['assistant']?['owner'] = who;
      for (final m in rows(transfer['assistant']?['items'])) {
        m['owner'] = who;
      }
      for (final m in rows(transfer['outcomes'])) {
        m['owner'] = who;
      }
    }
    final d = stored ?? migrateOwner(transfer ?? fresh(), who, DateTime.now());
    if (stored != null && transfer != null) {
      toast('Existing Google profile opened. Guest records remain separate.');
    }
    if (who != 'guest' && stored == null) {
      d['profile']['name'] ??= FirebaseAuth.instance.currentUser?.displayName;
    }
    if (stored == null) {
      d['recipes'] = rows(d['recipes']).isEmpty ? catalog() : d['recipes'];
      await v.save(d);
    }
    if (stored == null && transfer != null) {
      final checked = await v.load();
      if (checked == null || jsonEncode(checked) != jsonEncode(d)) {
        throw StateError('Transfer validation failed');
      }
      if (transfer['assistant'] != null) await VaultForGuest.erase(v);
    }
    await secure.write(key: 'active', value: who);
    pendingWeek = null;
    alarmIssue = null;
    localAccess.clear();
    uid = who;
    vault = v;
    j0 = Journal(d);
    locked = data['lock'] == true;
    loading = false;
    tab = 0;
    date = j.now();
    period = '';
    composer.text = currentThread()?['draft'] ?? '';
    redraw();
    await alarms();
  }

  Future<void> login({bool guest = false, bool link = false}) async {
    if (!guest && !google) {
      await confirm(
        'Google sign-in needs configuration',
        'This installation has no working Dayleaf Firebase configuration. You can still use all local tools.',
        yes: 'Got it',
      );
      return;
    }
    if (loading) return;
    final transfer =
        link &&
            await confirm(
              'Keep these records with my account?',
              '${j.products.length} products, ${j.logs.length} logs and ${j.plans.length} plans will move to a new Google profile on this phone. Existing profiles stay separate. Cancel to leave guest records here.',
              yes: 'Move if new',
            )
        ? copy(data)
        : null;
    if (transfer != null) {
      if (!await confirm(
        'Move saved memories too?',
        'Move to the new profile only after verifying the destination. Cancel to copy ordinary records while keeping this local profile and its memories.',
        yes: 'Move memories',
      )) {
        final clean = journalExport(transfer);
        transfer
          ..clear()
          ..addAll(clean);
      } else {
        transfer['assistant'] ??= copy(controls);
      }
    }
    loading = true;
    redraw();
    try {
      if (guest) {
        await openProfile('guest');
        return;
      }
      final user = await GoogleSignIn.instance.authenticate();
      final result = await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(idToken: user.authentication.idToken),
      );
      if (link) await leave(signout: false);
      await openProfile(result.user!.uid, transfer: transfer);
    } catch (_) {
      loading = false;
      redraw();
      toast(
        '${guest ? "Local profile" : "Google sign-in"} could not open or was cancelled. Try again.',
      );
    }
  }

  Future<void> leave({bool erase = false, bool signout = true}) async {
    stop();
    await localQwen.release().catchError((_) {});
    resetContext();
    locked = true;
    redraw();
    try {
      await device.invokeMethod('reminders', []);
    } catch (_) {}
    await secure.delete(key: 'active');
    if (erase) await vault?.erase();
    await vault?.close();
    vault = null;
    if (signout && uid != 'guest' && google) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    nav.currentState!.popUntil((r) => r.isFirst);
    messenger.currentState?.clearSnackBars();
    j0 = null;
    composer.clear();
    temporary = null;
    resetContext();
    localAccess.clear();
    pendingWeek = null;
    filter = 'All';
    query = '';
    dept = null;
    focusProduct = null;
    endOfReview = null;
    span = 7;
    locked = false;
    tab = 0;
    pendingWeek = null;
    alarmIssue = null;
    uid = 'guest';
    redraw();
  }

  Future<void> page(
    String title,
    List<Widget> Function(VoidCallback) body, {
    Widget? action,
  }) async {
    await nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (c) => ValueListenableBuilder(
          valueListenable: refresh,
          builder: (_, value, child) => StatefulBuilder(
            builder: (c, set) {
              if (j0 == null) return const SizedBox();
              return Scaffold(
                appBar: AppBar(title: Text(title), actions: [?action]),
                body: SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 64),
                    children: body(() => set(() {})),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void back() => nav.currentState!.pop();
  void switchTo(int index) {
    if (index != 4) {
      publicSearch.cancel();
      publicResult = null;
    }
    if (index != 4 && sending) {
      stop();
      save();
    }
    if (index != 4 && temporary != null) {
      stop();
      temporary = null;
      resetContext();
      localAccess.clear();
      pendingWeek = null;
      composer.text = currentThread()?['draft'] ?? '';
    }
    tab = index;
    redraw();
  }

  Widget heading(String s) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(s, style: t.textTheme.titleLarge),
  );
  Widget caption(String s) => Text(
    s,
    style: t.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
      height: 1.5,
    ),
  );
  Widget panel(List<Widget> children, {bool tinted = false}) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: tinted
          ? colors.primaryContainer
          : (t.brightness == Brightness.light
                ? Colors.white
                : colors.surfaceContainer),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: colors.outlineVariant.withValues(alpha: .42)),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
  Widget screen(String name, List<Widget> children) => ListView(
    key: PageStorageKey(name),
    padding: const EdgeInsets.fromLTRB(21, 14, 21, 36),
    children: [
      Row(
        children: [
          Expanded(child: Text(name, style: t.textTheme.headlineLarge)),
          profileButton(),
        ],
      ),
      gap,
      ...children,
    ],
  );
  Widget profileButton() => IconButton(
    tooltip: 'Profile and settings',
    onPressed: settings,
    icon: CircleAvatar(
      backgroundColor: colors.primaryContainer,
      child: p['name'] == null
          ? const Icon(Icons.person_outline_rounded)
          : Text(p['name'].toString().characters.first.toUpperCase()),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final dark = j0?.data['theme'];
    return MaterialApp(
      navigatorKey: nav,
      scaffoldMessengerKey: messenger,
      debugShowCheckedModeBanner: false,
      title: 'Dayleaf',
      highContrastTheme: theme(false).copyWith(
        colorScheme: theme(
          false,
        ).colorScheme.copyWith(onSurface: Colors.black, outline: Colors.black),
      ),
      highContrastDarkTheme: theme(true).copyWith(
        colorScheme: theme(
          true,
        ).colorScheme.copyWith(onSurface: Colors.white, outline: Colors.white),
      ),
      theme: theme(false),
      darkTheme: theme(true),
      themeMode: dark == 'Dark'
          ? ThemeMode.dark
          : dark == 'Light'
          ? ThemeMode.light
          : ThemeMode.system,
      builder: (c, child) => Stack(
        children: [
          AbsorbPointer(absorbing: commitGate.busy, child: child!),
          if (locked)
            Positioned.fill(
              child: Material(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: button('Unlock Dayleaf', unlock),
                  ),
                ),
              ),
            ),
        ],
      ),
      home: Builder(
        builder: (ctx) {
          if (loading) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (j0 == null) return welcome();
          if (data['ready'] != true) return setup();
          return Scaffold(
            body: SafeArea(
              child: IndexedStack(
                index: tab,
                children: [today(), care(), shelf(), progress(), askScreen()],
              ),
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: switchTo,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.wb_sunny_outlined),
                  label: 'Today',
                ),
                NavigationDestination(
                  icon: Icon(Icons.spa_outlined),
                  label: 'Care',
                ),
                NavigationDestination(
                  icon: Icon(Icons.inventory_2_outlined),
                  label: 'Shelf',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_rounded),
                  label: 'Progress',
                ),
                NavigationDestination(
                  icon: Icon(Icons.chat_bubble_outline_rounded),
                  label: 'Ask',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class VaultForGuest {
  static Future<void> erase(Vault current) async {
    await current.db.delete('profiles', where: 'owner=?', whereArgs: ['guest']);
    await secure.delete(key: 'key.guest');
    await secure.delete(key: 'plan.guest');
  }
}
