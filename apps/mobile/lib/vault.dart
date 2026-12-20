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
  for (final name in [
    'products',
    'logs',
    'plans',
    'threads',
    'recipes',
    'preferences',
  ]) {
    if (value[name] is! List) throw const FormatException();
    rows(value[name]);
  }
  return value;
}

Future<SecretKey> derive(String password, List<int> salt) => Pbkdf2(
  macAlgorithm: Hmac.sha256(),
  iterations: 600000,
  bits: 256,
).deriveKeyFromPassword(password: password, nonce: salt);
Future<Uint8List> backup(
  RowData data,
  String password, {
  bool media = true,
}) async {
  if (password.length < 10) throw const FormatException();
  final salt = cipher.newNonce();
  final d = copy(data)
    ..remove('gateway')
    ..remove('lock')
    ..remove('lastSuccess');
  if (!media) {
    for (final r in [...d['products'], ...d['logs']]) {
      r.remove('photo');
    }
  }
  return Uint8List.fromList([
    1,
    ...salt,
    ...await seal(d, await derive(password, salt)),
  ]);
}

Future<RowData> restore(Uint8List bytes, String password) async {
  if (bytes.length < 42 || bytes.first != 1) throw const FormatException();
  return openBox(
    bytes.sublist(13),
    await derive(password, bytes.sublist(1, 13)),
  );
}

class Vault {
  final String uid;
  Vault(this.uid);
  late final Database db;
  late final SecretKey key;
  Future<void> _writes = Future.value();
  Future<RowData?> load() async {
    db = await openDatabase(
      'dayleaf.sqlite',
      version: 1,
      onCreate: (db, _) => db.execute(
        'CREATE TABLE profiles (owner TEXT PRIMARY KEY, payload BLOB NOT NULL)',
      ),
    );
    final existing = await db.query(
      'profiles',
      where: 'owner=?',
      whereArgs: [uid],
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
    return existing.isEmpty
        ? null
        : openBox(existing.first['payload'] as Uint8List, key);
  }

  Future<void> save(RowData data) {
    final snapshot = copy(data);
    final next = _writes.then((_) async {
      final bytes = await seal(snapshot, key);
      await db.transaction((tx) async {
        await tx.insert('profiles', {
          'owner': uid,
          'payload': Uint8List.fromList(bytes),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      });
    });
    _writes = next.catchError((Object _) {});
    return next;
  }

  Future<void> erase() async {
    await _writes;
    await db.delete('profiles', where: 'owner=?', whereArgs: [uid]);
    for (final prefix in ['key', 'device', 'lock']) {
      await secure.delete(key: '$prefix.$uid');
    }
  }

  Future<void> close() async {
    await _writes;
    await db.close();
  }
}
