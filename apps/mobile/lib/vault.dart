import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';
import 'domain.dart';

final cipher = AesGcm.with256bits();
const secure = FlutterSecureStorage();
Future<List<int>> seal(RowData data, SecretKey key) async =>
    (await cipher.encrypt(
      utf8.encode(jsonEncode(data)),
      secretKey: key,
    )).concatenation();
Future<RowData> openBox(List<int> bytes, SecretKey key) async {
  final plain = await cipher.decrypt(
    SecretBox.fromConcatenation(bytes, nonceLength: 12, macLength: 16),
    secretKey: key,
  );
  final RowData value = jsonDecode(utf8.decode(plain));
  if (value['schema'] != 1 ||
      value['profile'] is! Map ||
      value['profile']['modules'] is! List ||
      value['events'] is! Map ||
      value['meals'] is! Map) {
    throw const FormatException();
  }
  for (final name in ['products', 'logs', 'plans', 'threads', 'recipes']) {
    if (value[name] is! List) throw const FormatException();
    rows(value[name]);
  }
  if (value['preferences'] is! List ||
      value['preferences'].any((x) => x is! String)) {
    throw const FormatException();
  }
  final profile = value['profile'];
  for (final field in ['days', 'wash', 'modules']) {
    if (profile[field] is! List || profile[field].any((x) => x is! String)) {
      throw const FormatException();
    }
  }
  for (final r in [...rows(value['products']), ...rows(value['logs'])]) {
    if (r['id'] is! String) throw const FormatException();
    if (r['photo'] != null) base64Decode(r['photo']);
  }
  for (final r in rows(value['products'])) {
    if (r['name'] is! String ||
        r['name'].isEmpty ||
        !roles.contains(r['role'])) {
      throw const FormatException();
    }
  }
  for (final plan in rows(value['plans'])) {
    DateTime.parse(plan['from']);
    if (plan['steps'] is! List) throw const FormatException();
    for (final s in rows(plan['steps'])) {
      if (!periods.contains(s['slot']) ||
          s['id'] is! String ||
          s['name'] is! String ||
          int.parse(s['minutes']) < 1) {
        throw const FormatException();
      }
    }
  }
  if (value.containsKey('calendar')) {
    final days = value['calendar'];
    if (days is! RowData) throw const FormatException();
    for (final date in days.entries) {
      if (day(DateTime.parse(date.key)) != date.key || date.value is! RowData) {
        throw const FormatException();
      }
      for (final entry in (date.value as RowData).entries) {
        final s = entry.value;
        if (s == null) continue;
        if (s is! RowData ||
            entry.key != s['id'] ||
            !modules.contains(s['dept']) ||
            !periods.contains(s['slot']) ||
            s['name'] is! String ||
            s['minutes'] is! String ||
            (int.tryParse(s['minutes']) ?? 0) < 1 ||
            (s['at'] != null &&
                (s['at'] is! String ||
                    !RegExp(
                      r'^(0[7-9]|1[0-9]|2[01]):[0-5][0-9]$',
                    ).hasMatch(s['at'])))) {
          throw const FormatException();
        }
      }
    }
  }
  final receipt = value['receipt'];
  if (receipt != null &&
      (receipt is! RowData ||
          receipt['key'] is! String ||
          receipt['applied'] is! RowData ||
          receipt['old'] is! RowData ||
          receipt['meals'] is! RowData ||
          receipt['wish'] is! List)) {
    throw const FormatException();
  }
  for (final e in value['events'].values) {
    if (e['snapshot'] is! Map || e['step'] is! String) {
      throw const FormatException();
    }
    DateTime.parse(e['date']);
  }
  for (final m in rows(value['threads'])) {
    if (m['messages'] is! List) throw const FormatException();
    for (final message in rows(m['messages'])) {
      if (message['text'] is! String) throw const FormatException();
      rows(jsonDecode(message['context'] ?? '[]'));
    }
  }
  return value;
}

Future<SecretKey> derive(String password, List<int> salt) => Pbkdf2(
  macAlgorithm: Hmac.sha256(),
  iterations: 600000,
  bits: 256,
).deriveKeyFromPassword(password: password, nonce: salt);
// Export ordinary journal sections only. Private assistant fields are separate.
RowData journalExport(RowData input, {bool media = true}) {
  const fields = {
    'schema',
    'profile',
    'products',
    'plans',
    'events',
    'logs',
    'meals',
    'recipes',
    'calendar',
    'ready',
    'setup',
    'alerts',
    'hourMorning',
    'hourMidday',
    'hourEvening',
    'reviews',
    'shopping',
    'theme',
    'outcomes',
  };
  final d = copy({
    for (final k in fields)
      if (input.containsKey(k)) k: input[k],
    'threads': [],
    'preferences': [],
  });
  const denied = {
    'assistant',
    'memories',
    'memory',
    'preferences',
    'context',
    'threads',
    'messages',
    'draft',
    'prompt',
    'suggestions',
    'lastSuccess',
    'credentials',
    'query',
    'owner',
    'route',
    'gateway',
    'lookup',
    'provider',
    'memoryId',
    'modelSelection',
    'token',
    'access',
  };
  void scrub(dynamic o) {
    if (o is Map) {
      o.removeWhere((k, v) => denied.contains(k) || (!media && k == 'photo'));
      o.values.forEach(scrub);
    }
    if (o is List) {
      for (final x in o) {
        scrub(x);
      }
    }
  }

  d.values.forEach(scrub);
  return d;
}

Future<Uint8List> backup(
  RowData data,
  String password, {
  bool media = true,
}) async {
  if (password.length < 10) throw const FormatException();
  final salt = cipher.newNonce();
  final d = journalExport(data, media: media);
  return Uint8List.fromList([
    1,
    ...salt,
    ...await seal(d, await derive(password, salt)),
  ]);
}

Future<RowData> restore(Uint8List bytes, String password) async {
  if (bytes.length < 42 || bytes.first != 1) throw const FormatException();
  return journalExport(
    await openBox(
      bytes.sublist(13),
      await derive(password, bytes.sublist(1, 13)),
    ),
  );
}

const profileSql =
    'CREATE TABLE profiles (owner TEXT NOT NULL, part INTEGER NOT NULL, payload BLOB NOT NULL, PRIMARY KEY(owner,part))';

class Vault {
  final String uid;
  Vault(this.uid);
  late final Database db;
  late final SecretKey key;
  Future<void> _writes = Future.value();
  Future<RowData?> load() async {
    db = await openDatabase(
      'dayleaf.sqlite',
      version: 2,
      onCreate: (db, _) => db.execute(profileSql),
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion == 1) {
          await db.execute('ALTER TABLE profiles RENAME TO old_profiles');
          await db.execute(profileSql);
          await db.execute(
            "WITH RECURSIVE slices(owner,part,n) AS (SELECT owner,0,length(payload) FROM old_profiles UNION ALL SELECT owner,part+1,n FROM slices WHERE (part+1)*262144<n) INSERT INTO profiles SELECT s.owner,s.part,substr(o.payload,s.part*262144+1,262144) FROM slices s JOIN old_profiles o ON s.owner=o.owner",
          );
          await db.execute('DROP TABLE old_profiles');
        }
      },
    );
    final existing = await db.query(
      'profiles',
      where: 'owner=?',
      whereArgs: [uid],
      orderBy: 'part',
    );
    final material = await secure.read(key: 'key.$uid');
    if (material == null) {
      if (existing.isNotEmpty) throw StateError('Key unavailable');
      key = await cipher.newSecretKey();
      await secure.write(
        key: 'key.$uid',
        value: base64Encode(await key.extractBytes()),
      );
    } else {
      key = SecretKey(base64Decode(material));
    }
    for (final r in await db.rawQuery('SELECT DISTINCT owner FROM profiles')) {
      await secure.delete(key: 'plan.${r["owner"]}');
    }
    if (existing.isEmpty) return null;
    final original = await openBox([
      for (final row in existing) ...(row['payload'] as Uint8List),
    ], key);
    final result = migrateOwner(original, uid, DateTime.now());
    if (jsonEncode(original) != jsonEncode(result)) await save(result);
    return result;
  }

  Future<void> save(RowData data) {
    final snapshot = copy(data);
    if (snapshot['assistant'] != null &&
        snapshot['assistant']['owner'] != uid) {
      throw StateError('Profile mismatch');
    }
    final next = _writes.then((_) async {
      final bytes = await seal(snapshot, key);
      await db.transaction((tx) async {
        await tx.delete('profiles', where: 'owner=?', whereArgs: [uid]);
        const block = 262144;
        for (int i = 0; i < bytes.length; i += block) {
          await tx.insert('profiles', {
            'owner': uid,
            'part': i ~/ block,
            'payload': Uint8List.fromList(
              bytes.sublist(i, (i + block).clamp(0, bytes.length)),
            ),
          });
        }
      });
    });
    _writes = next.catchError((Object _) {});
    return next;
  }

  Future<void> erase() async {
    await _writes;
    await db.delete('profiles', where: 'owner=?', whereArgs: [uid]);
    for (final prefix in ['key', 'device', 'lock', 'plan']) {
      await secure.delete(key: '$prefix.$uid');
    }
  }

  Future<void> close() async {
    await _writes;
    await db.close();
  }
}
