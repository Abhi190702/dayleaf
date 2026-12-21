import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'domain.dart';
import 'terms.dart';
part 'brand_references.dart';

const indiaStores = {
  'beminimalist.co': 'Minimalist',
  'plumgoodness.com': 'Plum',
  'foxtale.in': 'Foxtale',
  'www.reequil.com': "Re'equil",
  'consciouschemist.com': 'Conscious Chemist',
  'www.dotandkey.com': 'Dot & Key',
  'discoverpilgrim.com': 'Pilgrim',
  'www.fixderma.com': 'Fixderma',
};

// Only these public search terms may leave the phone. User-entered filters,
// including brand, product, price and goal text, are matched locally.
const catalogTopics = [
  'moisturizer',
  'vitamin c',
  'azelaic acid',
  'conditioner',
  'shampoo',
  'body lotion',
  'body wash',
  'sunscreen',
  'cleanser',
  'serum',
  'hair serum',
  'hair mask',
  'hair oil',
  'niacinamide',
  'salicylic acid',
  'retinol',
  'ceramide',
  'face wash',
  'body butter',
];

String searchable(String text) => lexical(text)
    .replaceAll('moisturiser', 'moisturizer')
    .replaceAll('moisturising', 'moisturizing')
    .replaceAll('azealic', 'azelaic')
    .replaceAll('fizzy', 'frizzy');

String topicFor(String input) {
  final text = searchable(input);
  for (final topic
      in catalogTopics.toList()..sort((a, b) => b.length.compareTo(a.length))) {
    if (text.contains(topic)) return topic;
  }
  if (text.contains('hair') || text.contains('frizz')) return 'conditioner';
  if (text.contains('body') || text.contains('lotion')) return 'body lotion';
  return 'moisturizer';
}

String roleForListing(String title) {
  final v = searchable(title);
  if (RegExp(r'\b(set|kit|combo|duo|bundle|trio)\b').hasMatch(v)) {
    return 'Other';
  }
  if (v.contains('body wash') || v.contains('shower gel')) return 'Body wash';
  if (v.contains('body') && RegExp('lotion|cream|butter|moistur').hasMatch(v)) {
    return 'Lotion';
  }
  if (v.contains('shampoo')) return 'Shampoo';
  if (v.contains('leave in')) return 'Styling';
  if (v.contains('conditioner')) return 'Conditioner';
  if (v.contains('hair') || v.contains('scalp')) return 'Styling';
  if (v.contains('sunscreen')) return 'Sunscreen';
  if (v.contains('face wash') || v.contains('cleanser')) return 'Cleanser';
  if (v.contains('serum')) return 'Serum';
  if (v.contains('moisturizer') || v.contains('hydrating face cream')) {
    return 'Moisturiser';
  }
  return 'Other';
}

bool validHandle(String h) => RegExp(r'^[a-z0-9][a-z0-9-]{0,199}$').hasMatch(h);
Uri? listingLink(dynamic raw) {
  if (raw is! String) return null;
  final u = Uri.tryParse(raw);
  if (u == null ||
      u.scheme != 'https' ||
      u.hasPort ||
      u.userInfo.isNotEmpty ||
      !indiaStores.containsKey(u.host) ||
      u.pathSegments.length != 2 ||
      u.pathSegments.first != 'products' ||
      !validHandle(u.pathSegments.last)) {
    return null;
  }
  final v = u.queryParameters['variant'];
  return Uri.https(
    u.host,
    u.path,
    v != null && RegExp(r'^\d{1,22}$').hasMatch(v) ? {'variant': v} : null,
  );
}

class Listing {
  final String host, handle, name, variant, variantId;
  final int? paise;
  final bool? available;
  final Uri? image;
  final DateTime? checked;
  const Listing(
    this.host,
    this.handle,
    this.name, {
    this.variant = '',
    this.variantId = '',
    this.paise,
    this.available,
    this.image,
    this.checked,
  });
  String get brand => indiaStores[host]!;
  String get role => roleForListing(name);
  Uri get link => Uri.https(
    host,
    '/products/$handle',
    variantId.isEmpty ? null : {'variant': variantId},
  );
  String get text => '$brand $name $variant';
  bool matches(String input) {
    final haystack = searchable('$text $role $handle');
    return searchable(input).split(' ').every(haystack.contains);
  }

  // Never infer quantity from an ingredient percentage, bundle or shipping weight.
  RowData draft({required bool inr}) {
    final sizes = RegExp(
      r'\b(\d+(?:\.\d+)?)\s*(ml|gm|g)\b',
      caseSensitive: false,
    );
    final text = variant.isEmpty ? name : variant;
    final all = sizes.allMatches(text).toList();
    final size =
        all.length == 1 &&
            !RegExp(
              r'pack|combo|duo|bundle|×|\b\d+\s*[x+]\s*\d',
              caseSensitive: false,
            ).hasMatch('$name $variant')
        ? all.single
        : null;
    return {
      'name': name,
      'brand': brand,
      'role': role,
      'source': link.toString(),
      'market': 'India',
      if (variant.isNotEmpty) 'variant': variant,
      if (size != null && number(size[1])! > 0) ...{
        'size': size[1],
        'unit': size[2]!.toLowerCase() == 'ml' ? 'ml' : 'g',
      },
      if (inr && paise != null && checked != null) ...{
        'cost': fmt(paise! / 100),
        'priced': day(checked!),
      },
      'reviewed': false,
      'cleared': false,
    };
  }
}

// Product identities only. Fetch current variants and price directly from
// the brand. Never ship a guessed price, ingredient list or availability.
final indiaIndex = const [
  Listing(
    'beminimalist.co',
    'marula-05-moisturizer',
    'Marula Oil 05% Moisturiser',
  ),
  Listing(
    'beminimalist.co',
    'vitamin-c-ethyl-ascorbic-acid-10-acetyl-glucosamine-1',
    'Vitamin C 10% Serum',
  ),
  Listing(
    'beminimalist.co',
    'vitamin-c-e-ferulic-16',
    'Vitamin C + E + Ferulic 16% Serum',
  ),
  Listing(
    'beminimalist.co',
    'maleic-bond-repair-complex-3-5-shampoo',
    'Maleic Bond Repair Complex 3.5% Shampoo',
  ),
  Listing(
    'foxtale.in',
    'nourishing-moisturizer-with-kokum-butter',
    'Tri-Butter Nourishing Moisturizer with Kokum Butter',
  ),
  Listing(
    'foxtale.in',
    'oil-balancing-moisturizer',
    'Oil Balancing Moisturizer',
  ),
  Listing(
    'foxtale.in',
    'c-for-yourself-vitamin-c-serum',
    '15% Pure Vitamin C Serum',
  ),
  Listing(
    'consciouschemist.com',
    'azicalm-redness-inflammation-relief-cream-10-azelaic-acid',
    'Azicalm 10% Azelaic Acid Cream',
  ),
  Listing(
    'plumgoodness.com',
    'plum-volcanic-minerals-moisture-balance-conditioner',
    'Volcanic Minerals Moisture Balance Conditioner',
  ),
  Listing(
    'plumgoodness.com',
    'coconut-milk-peptides-strength-shine-shampoo',
    'Coconut Milk & Peptides Strength & Shine Shampoo',
  ),
  Listing(
    'plumgoodness.com',
    'coconut-milk-peptides-strength-shine-conditioner-strengthens-hair-enhances-hairs-shine-100-vegan-makes-hair-soft-prevents-hair-breakage',
    'Coconut Milk & Peptides Strength & Shine Conditioner',
  ),
  Listing(
    'plumgoodness.com',
    'plum-bodylovin-vanilla-caramello-body-lotion',
    'Vanilla Caramello Body Lotion',
  ),
  Listing(
    'plumgoodness.com',
    'marshmallow-melt-body-lotion-by-plum-bodylovin',
    'Marshmallow Melt Body Lotion',
  ),
  Listing(
    'www.reequil.com',
    'babassu-anti-frizz-and-smoothening-hair-conditioner',
    'Babassu Anti-Frizz & Smoothening Hair Conditioner',
  ),
  Listing(
    'www.dotandkey.com',
    'dot-key-ceramides-hyaluronic-hydrating-face-cream-i-repairs-skin-barrier-intense-moisturization-sensitive-dry-skin-fragrance-free',
    'Barrier Repair Moisturizer with Hyaluronic Acid & Ceramides',
  ),
  Listing(
    'discoverpilgrim.com',
    '2-vitamin-c-oil-free-moisturizer',
    '2% Vitamin C Oil-Free Moisturizer',
  ),
  Listing(
    'www.fixderma.com',
    'salicylic-acid-serum',
    'Salicylic Acid Acne Defence Face Serum',
  ),
].map(_directoryListing).toList(growable: false);

Uri? photoUri(dynamic value, String host) {
  if (value is Map) value = value['src'] ?? value['url'];
  if (value is! String) return null;
  final u = Uri.tryParse(value.startsWith('//') ? 'https:$value' : value);
  if (u == null ||
      u.scheme != 'https' ||
      u.userInfo.isNotEmpty ||
      u.hasPort ||
      (u.host != 'cdn.shopify.com' && u.host != host) ||
      !RegExp(
        r'^/(s/files/|cdn/shop/)[\w./%-]+\.(jpg|png|webp|jpeg|avif)$',
        caseSensitive: false,
      ).hasMatch(u.path)) {
    return null;
  }
  final v = u.queryParameters['v'];
  return Uri.https(u.host, u.path, {
    'width': '320',
    if (v != null && RegExp(r'^\d+$').hasMatch(v)) 'v': v,
  });
}

List<Listing> parseListing(
  String host,
  String handle,
  RowData raw, {
  required bool inr,
  required DateTime now,
}) {
  if (!indiaStores.containsKey(host) ||
      !validHandle(handle) ||
      raw['handle'] != handle ||
      raw['variants'] is! List) {
    return [];
  }
  final name = raw['title'];
  if (name is! String || name.trim().isEmpty || name.length > 220) return [];
  final out = <Listing>[];
  for (final v in (raw['variants'] as List).whereType<RowData>().take(30)) {
    final id = v['id'].toString(), price = v['price'], label = v['title'];
    if (!RegExp(r'^\d{1,22}$').hasMatch(id) ||
        label is! String ||
        label.length > 120) {
      continue;
    }
    out.add(
      Listing(
        host,
        handle,
        name.trim(),
        variant: label == 'Default Title' ? '' : label,
        variantId: id,
        paise: inr && price is int && price > 0 && price < 100000000
            ? price
            : null,
        available: v['available'] is bool ? v['available'] : null,
        checked: now,
        image: photoUri(v['featured_image'] ?? raw['featured_image'], host),
      ),
    );
  }
  return out;
}

typedef CatalogRead = Future<Uint8List> Function(Uri url, bool image);

class IndiaLookup {
  final CatalogRead? transport;
  final _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 6)
    ..maxConnectionsPerHost = 3;
  bool _closed = false;
  final _paused = <String>{};
  IndiaLookup({this.transport});
  void close() {
    _closed = true;
    _client.close(force: true);
  }

  Future<Uint8List> _read(Uri u, bool image) async {
    if (_closed) throw StateError('Cancelled');
    if (_paused.contains(u.host)) throw const FormatException('Rate limit');
    if (transport != null) return transport!(u, image);
    final req = await _client.getUrl(u);
    req.followRedirects = false;
    req.headers.set(
      'User-Agent',
      'Dayleaf/1.2 (+https://github.com/Abhi190702/dayleaf)',
    );
    req.headers.set('Accept', image ? 'image/*' : 'application/json');
    final res = await req.close();
    if (res.statusCode == 429) _paused.add(u.host);
    final type = res.headers.contentType?.mimeType ?? '';
    if (res.statusCode != 200 ||
        (image
            ? !type.startsWith('image/')
            : ![
                'application/json',
                'text/javascript',
                'application/javascript',
              ].contains(type))) {
      await res.listen((_) {}).cancel();
      throw FormatException('HTTP ${res.statusCode} $type');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in res) {
      if (_closed || bytes.length + chunk.length > (image ? 600000 : 1500000)) {
        throw const FormatException('Size limit');
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  Future<RowData> _json(Uri u) async {
    final payload = await _read(u, false).timeout(const Duration(seconds: 9));
    if (_closed) throw StateError('Cancelled');
    return jsonDecode(utf8.decode(payload)) as RowData;
  }

  Future<Uint8List> picture(Listing item) async {
    final u = item.image;
    if (!indiaStores.containsKey(item.host) ||
        u == null ||
        photoUri(u.toString(), item.host) != u) {
      throw const FormatException('Image');
    }
    return _read(u, true).timeout(const Duration(seconds: 9));
  }

  Future<List<Listing>> search(
    String host,
    String term, {
    String? exact,
  }) async {
    if (!indiaStores.containsKey(host) ||
        !catalogTopics.contains(term) ||
        exact != null &&
            !indiaIndex.any((x) => x.host == host && x.handle == exact)) {
      throw const FormatException('Select a public topic or listing');
    }
    final handles = <String>{};
    if (exact != null) {
      handles.add(exact);
    } else {
      handles.addAll(
        indiaIndex
            .where((x) => x.host == host && x.matches(term))
            .map((x) => x.handle),
      );
      try {
        final response = await _json(
          Uri.https(host, '/search/suggest.json', {
            'q': term,
            'resources[type]': 'product',
            'resources[limit]': '5',
          }),
        );
        for (final p in response['resources']['results']['products']) {
          final h = p['handle'];
          if (h is String && validHandle(h)) handles.add(h);
        }
      } catch (_) {
        if (handles.isEmpty) rethrow;
      }
    }
    if (_paused.contains(host)) throw const FormatException('Rate limit');
    if (handles.isEmpty) return [];
    bool inr = false;
    try {
      inr = (await _json(Uri.https(host, '/cart.js')))['currency'] == 'INR';
    } catch (_) {
      /* Currency unavailable. Show product without price. */
    }
    final groups = await Future.wait(
      handles.take(5).map((h) async {
        try {
          return parseListing(
            host,
            h,
            await _json(Uri.https(host, '/products/$h.js')),
            inr: inr,
            now: DateTime.now(),
          );
        } catch (_) {
          if (exact != null) rethrow;
          return <Listing>[];
        }
      }),
    );
    if (_closed) throw StateError('Cancelled');
    final matches = groups.expand((a) => a).toList();
    if (matches.isEmpty) throw const FormatException('No verified variants');
    return matches;
  }
}
