import 'dart:convert';
import 'dart:typed_data';
import 'package:dayleaf/domain.dart';
import 'package:dayleaf/india_catalog.dart';
import 'package:dayleaf/local_tools.dart';
import 'package:dayleaf/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'domain_test.dart' show sample;

void main() {
  final seed = indiaIndex.first;
  test(
    'Reference prices never become purchases and saved photo links are restricted',
    () {
      expect(indiaIndex.where((x) => x.image != null).length, 13);
      expect(indiaIndex.where((x) => x.paise != null).length, 8);
      for (final x in indiaIndex) {
        expect(x.checked, isNull);
        expect(x.draft(inr: true)['cost'], isNull);
        if (x.image != null) {
          expect(photoUri(x.image.toString(), x.host), x.image);
        }
      }
    },
  );
  test('Ask respects the lower cap and explains user observations', () {
    final j = sample();
    j.p['budget'] = '650';
    j.products.first['outcomeLog'] = [
      {'goal': 'Dry skin', 'value': 'Better', 'date': j.today},
    ];
    final answer = LocalResult.read(
      LocalIntent.detect('Is Cloud wash working for me?', []),
      j,
      'guest',
    );
    expect(answer.lines.join(' '), contains('1 better'));
    final result = LocalResult.read(
      LocalIntent.detect('Recommend a cleanser under ₹400', []),
      j,
      'guest',
    );
    expect(result.priceLimit, '400');
    expect(result.lines.join(' '), isNot(contains('First choice')));
  });
  final time = DateTime(2026, 12, 21);
  RowData pack(String handle) => {
    'handle': handle,
    'title': 'Test Face Moisturizer',
    'featured_image':
        '//cdn.shopify.com/s/files/1/123/files/a.jpg?v=12&tracker=abc',
    'variants': [
      {'id': 101, 'title': '50 ml', 'price': 49900, 'available': true},
      {'id': 102, 'title': '2 x 50 ml', 'price': 81900, 'available': false},
    ],
  };
  test('Every directory entry resolves to a fixed official product path', () {
    final links = indiaIndex.map((x) => x.link).toSet();
    expect(links.length, indiaIndex.length);
    for (final x in indiaIndex) {
      expect(listingLink(x.link.toString()), x.link);
    }
    expect(
      indiaIndex.where((x) => x.matches('Moisturiser')).length,
      greaterThan(1),
    );
    expect(indiaIndex.any((x) => x.matches('azealic acid cream')), isTrue);
    expect(indiaIndex.any((x) => x.matches('vitamin c serum')), isTrue);
    expect(listingLink('https://other.invalid/products/name'), isNull);
    expect(listingLink('https://plumgoodness.com/login'), isNull);
    expect(
      photoUri('https://other.invalid/s/files/product.jpg', seed.host),
      isNull,
    );
  });
  test('Pack identity stays separate from price, size, and label approval', () {
    final rows = parseListing(
      seed.host,
      seed.handle,
      pack(seed.handle),
      inr: true,
      now: time,
    );
    expect(rows.length, 2);
    expect(rows.first.image!.queryParameters, {'v': '12', 'width': '320'});
    final d = rows.first.draft(inr: true);
    expect(d['size'], '50');
    expect(d['unit'], 'ml');
    expect(d['cost'], '499');
    expect(d['reviewed'], false);
    expect(d['cleared'], false);
    expect(d['source'], endsWith('?variant=101'));
    expect(rows.last.draft(inr: true)['size'], isNull);
    expect(rows.last.available, false);
    expect(rows.first.draft(inr: false)['cost'], isNull);
    expect(
      parseListing(
        seed.host,
        seed.handle,
        pack('different'),
        inr: true,
        now: time,
      ),
      isEmpty,
    );
    expect(
      parseListing(
        seed.host,
        seed.handle,
        pack(seed.handle),
        inr: false,
        now: time,
      ).first.paise,
      isNull,
    );
  });
  test(
    'Only fixed public terms reach transport. Fail closed after cancellation',
    () async {
      final urls = <Uri>[];
      final net = IndiaLookup(
        transport: (url, image) async {
          urls.add(url);
          final payload = url.path == '/cart.js'
              ? {'currency': 'INR'}
              : url.path == '/search/suggest.json'
              ? {
                  'resources': {
                    'results': {
                      'products': [
                        {'handle': 'a-bottle'},
                        {'handle': '../cart'},
                      ],
                    },
                  },
                }
              : pack(url.pathSegments.last.split('.').first);
          return Uint8List.fromList(utf8.encode(jsonEncode(payload)));
        },
      );
      await expectLater(
        net.search(seed.host, 'private notes'),
        throwsFormatException,
      );
      await expectLater(
        net.search('other.invalid', 'serum'),
        throwsFormatException,
      );
      await expectLater(
        net.search(seed.host, 'serum', exact: 'arbitrary'),
        throwsFormatException,
      );
      expect(urls, isEmpty);
      final result = await net.search(seed.host, 'conditioner');
      expect(result.first.paise, 49900);
      expect(urls.first.queryParameters['q'], 'conditioner');
      expect(
        urls.every((u) => u.host == seed.host && u.scheme == 'https'),
        isTrue,
      );
      expect(urls.length, 3);
      net.close();
      await expectLater(net.search(seed.host, 'conditioner'), throwsStateError);
      expect(urls.length, 3);
    },
  );
  test(
    'Refill dates use actual consumption. Undo and missing amounts remove forecast',
    () {
      final j = sample();
      final item = j.products.first
        ..['size'] = '10'
        ..['lead'] = '3';
      for (var i = 0; i < 3; i++) {
        j.record(
          {'id': 'a', 'item': 'A', 'name': 'Wash'},
          day(offset(j.now(), i - 2)),
          'Done',
          amount: i + 1,
        );
      }
      expect(j.left(item), 4);
      final prediction = j.forecast(item)!;
      expect(prediction.days, 2);
      expect(prediction.reorder, j.today);
      expect(prediction.runsOut, '2026-12-23');
      j.data['alerts'] = ['Refill & expiry'];
      expect(reminderTimes(j), contains('2026:12:21:18:0'));
      expect(j.refillDue(item), isTrue);
      final intent = LocalIntent.detect('When will my Cloud wash run out?', []);
      expect(intent.groups, contains('Shelf'));
      final answer = LocalResult.read(intent, j, 'guest');
      expect(answer.lines.join(' '), contains('About 2 days'));
      j.undo('2026-12-21/a');
      expect(j.forecast(item), isNull);
      expect(j.left(item), 7);
      item.remove('dose');
      j.record({'id': 'b', 'item': 'A', 'name': 'Wash'}, j.today, 'Done');
      expect(j.forecast(item), isNull);
      expect(j.left(item), 7);
    },
  );
  test(
    'User goals rank eligible bottles and never bypass allergy or budget',
    () {
      final j = sample();
      final item = j.products.first;
      j.p['skin'] = 'Dry';
      j.p['budget'] = '460';
      final second = <String, dynamic>{
        ...item,
        'id': 'B',
        'name': 'Rich cleanser',
        'benefits': ['Dry skin'],
        'cost': '400',
      };
      final third = <String, dynamic>{
        ...item,
        'id': 'C',
        'name': 'Other wash',
        'cost': '200',
        'label': 'Water',
      };
      j.data['products'].addAll([second, third]);
      expect(j.alternatives(item).first['id'], 'B');
      j.p['allergies'] = 'Niacinamide';
      expect(j.alternatives(item).single['id'], 'C');
      third['careHold'] = true;
      expect(j.alternatives(item), isEmpty);
      expect(j.goalProgress(), contains('Dry skin'));
      j.p['mutedFocus'] = ['Dry skin'];
      expect(j.careFocus, isEmpty);
    },
  );
  test(
    'Dry hair and dry skin use different roles and enforce the spending limit',
    () {
      final j = sample();
      j.p['budget'] = '600';
      j.data['products'].addAll([
        {
          ...j.products.first,
          'id': 'hair',
          'name': 'Silk',
          'role': 'Conditioner',
          'cost': '375',
        },
        {
          ...j.products.first,
          'id': 'skin',
          'name': 'Spring',
          'role': 'Moisturiser',
          'cost': '400',
        },
      ]);
      LocalResult answer(String q) =>
          LocalResult.read(LocalIntent.detect(q, []), j, 'guest');
      final hair = answer('Best product for dry frizzy hair under ₹450');
      expect(hair.cited, ['hair']);
      expect(hair.priceLimit, '450');
      expect(hair.marketRole, 'Conditioner');
      expect(
        answer('Recommend something for dry skin under ₹350').cited,
        isEmpty,
      );
      expect(answer('Suggest a product for dry skin under ₹450').cited, [
        'skin',
      ]);
      expect(
        answer('Suggest a product for dry skin, owned only').marketRole,
        isNull,
      );
    },
  );
  testWidgets(
    'Open offline directory, select exact azelaic cream, verify editable form',
    (tester) async {
      final j = sample();
      j.data['ready'] = true;
      await tester.pumpWidget(Dayleaf(fixture: j));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shelf').last);
      await tester.pumpAndSettle();
      Future<void> choose(String title) async {
        final button = find.text(title).first;
        await tester.scrollUntilVisible(
          button,
          230,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 16,
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await tester.enterText(find.byType(TextField).first, 'azelaic acid');
      await tester.pumpAndSettle();
      await choose('Find products in India');
      await choose('Add to Shelf');
      expect(find.text('Azicalm 10% Azelaic Acid Cream'), findsOneWidget);
      expect(j.products.length, 1);
      await choose('Save product');
      expect(j.products.length, 2);
      final saved = j.products.last;
      expect(saved['brand'], 'Conscious Chemist');
      expect(saved['reviewed'], isFalse);
      expect(saved['cleared'], isFalse);
      expect(saved['state'], 'Owned');
      expect(j.events, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
