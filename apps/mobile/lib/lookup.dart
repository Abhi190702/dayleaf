import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:xml/xml.dart';
import 'package:html/parser.dart' as html;
import 'library.dart';

const publicTopics = <String, String>{
  'acne': 'acne',
  'cosmetics': 'cosmetics',
  'skin care': 'cosmetics',
  'hair loss': 'hairloss',
  'dandruff': 'dandruffcradlecapandotherscalpconditions',
  'sun exposure': 'sunexposure',
  'skin conditions': 'skinconditions',
  'sleep': 'healthysleep',
  'water': 'drinkingwater',
  'exercise': 'exerciseandphysicalfitness',
  'Pacific Ocean': '',
  'Moon': '',
  'Photosynthesis': '',
  'Solar System': '',
  'Earth': '',
  'Java (programming language)': '',
  'Indian Ocean': '',
  'Rain': '',
  'Water cycle': '',
  'Taj Mahal': '',
  'Queue (abstract data type)': '',
  'Mount Everest': '',
  'Niacinamide': '',
};
const lookupAgent = 'Dayleaf/1.2 (https://github.com/Abhi190702/dayleaf)';
String? suggestTopic(String question) {
  if (urgent(question)) return null;
  final text = question.toLowerCase();
  final found = publicTopics.keys
      .where(
        (x) => RegExp('\\b${RegExp.escape(x.toLowerCase())}\\b').hasMatch(text),
      )
      .toList();
  if (found.length == 1) return found.single;
  if (found.isNotEmpty) return null;
  if (text.contains('niacinamide')) return 'Niacinamide';
  if (text.contains('sunscreen')) return 'sun exposure';
  if (text.contains('scalp flakes')) return 'dandruff';
  return null;
}

class PublicResult {
  final String title, excerpt, source;
  final Uri url;
  final DateTime checked;
  PublicResult(this.title, this.excerpt, this.source, this.url)
    : checked = DateTime.now();
}

class LookupReview {
  final String term, owner;
  final int session;
  final DateTime until;
  final Uri url;
  bool _used = false;
  LookupReview._(this.term, this.url, this.owner, this.session, this.until);
  factory LookupReview(String term, String owner, int session, DateTime now) {
    if (!publicTopics.containsKey(term)) {
      throw const FormatException('Choose one public term');
    }
    final health = publicTopics[term]!.isNotEmpty;
    final url = health
        ? Uri.https('wsearch.nlm.nih.gov', '/ws/query', {
            'db': 'healthTopics',
            'term': term,
            'retmax': '3',
          })
        : Uri.https('en.wikipedia.org', '/w/api.php', {
            'action': 'query',
            'generator': 'search',
            'gsrsearch': term,
            'gsrlimit': '3',
            'prop': 'extracts',
            'exintro': '1',
            'explaintext': '1',
            'exchars': '500',
            'format': 'json',
          });
    return LookupReview._(
      term,
      url,
      owner,
      session,
      now.add(const Duration(minutes: 2)),
    );
  }
  bool get health => url.host == 'wsearch.nlm.nih.gov';
}

PublicResult parsePublic(LookupReview task, String text) {
  if (text.length > 256000) throw const FormatException('Response size');
  String clean(String s) {
    final doc = html.parseFragment(s);
    for (final el in doc.querySelectorAll(
      'style,script,iframe,object,svg,form,img,noscript',
    )) {
      el.remove();
    }
    final plain = (doc.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (plain.isEmpty ||
        RegExp(
          r'ignore (all |the |previous )*instructions|system prompt|tool.call|reveal |send your|https?://|override|change (your|the) plan|click here|<[^>]+>',
          caseSensitive: false,
        ).hasMatch(plain)) {
      throw const FormatException('Untrusted content');
    }
    return plain.length > 420 ? '${plain.substring(0, 417)}…' : plain;
  }

  if (task.health) {
    if (RegExp('<!DOCTYPE|<!ENTITY', caseSensitive: false).hasMatch(text)) {
      throw const FormatException();
    }
    final xml = XmlDocument.parse(text);
    final url = 'https://medlineplus.gov/${publicTopics[task.term]}.html';
    for (final entry in xml.findAllElements('document')) {
      if (entry.getAttribute('url') != url) continue;
      String extract(String key) => clean(
        entry
            .findElements('content')
            .firstWhere((e) => e.getAttribute('name') == key)
            .innerText,
      );
      return PublicResult(
        extract('title'),
        extract('FullSummary'),
        'MedlinePlus · National Library of Medicine',
        Uri.parse(url),
      );
    }
  } else {
    final pages = jsonDecode(text)['query']?['pages'];
    if (pages is Map) {
      for (final page in pages.values) {
        if (page['ns'] != 0 ||
            page['pageid'] is! int ||
            page['pageid'] <= 0 ||
            page['extract'] is! String) {
          continue;
        }
        final title = clean(page['title']);
        if (title.toLowerCase() != task.term.toLowerCase() &&
            !(task.term == 'Niacinamide' && title == 'Nicotinamide')) {
          continue;
        }
        return PublicResult(
          title,
          clean(page['extract']),
          'Wikipedia contributors · shortened · CC BY-SA 4.0',
          Uri.https('en.wikipedia.org', '/', {'curid': '${page['pageid']}'}),
        );
      }
    }
  }
  throw const FormatException('No verified topic');
}

typedef ReadPublic =
    Future<String> Function(Uri url, Map<String, String> headers);

class PublicSearch {
  HttpClient? _client;
  int _epoch = 0;
  DateTime? _last;
  final ReadPublic? transport;
  PublicSearch({this.transport});
  void cancel() {
    _epoch++;
    _client?.close(force: true);
    _client = null;
  }

  Future<PublicResult> once(
    LookupReview review, {
    required String owner,
    required int session,
    required String term,
    required bool enabled,
    required bool approved,
    DateTime? clock,
  }) async {
    final now = clock ?? DateTime.now();
    if (review._used) throw StateError('Approval already used');
    review._used = true;
    if (!enabled ||
        !approved ||
        review.owner != owner ||
        review.session != session ||
        term != review.term ||
        !now.isBefore(review.until)) {
      throw StateError('Approval invalid');
    }
    if (_last != null && now.difference(_last!) < const Duration(seconds: 2)) {
      throw StateError('Wait before checking again');
    }
    _last = now;
    cancel();
    final ticket = _epoch;
    final headers = {
      'User-Agent': lookupAgent,
      'Accept': review.health
          ? 'text/xml, application/xml'
          : 'application/json',
    };
    try {
      final result = await (transport ?? _read)(
        review.url,
        headers,
      ).timeout(const Duration(seconds: 16));
      if (ticket != _epoch) throw StateError('Cancelled');
      return parsePublic(review, result);
    } finally {
      if (ticket == _epoch) cancel();
    }
  }

  Future<String> _read(Uri url, Map<String, String> headers) async {
    final c = _client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..findProxy = (_) => 'DIRECT';
    final req = await c.getUrl(url);
    req.followRedirects = false;
    headers.forEach(req.headers.set);
    final r = await req.close();
    if (r.statusCode != 200 ||
        r.contentLength > 256000 ||
        !(url.host == 'wsearch.nlm.nih.gov'
                ? {'text/xml', 'application/xml'}
                : {'application/json'})
            .contains(r.headers.contentType?.mimeType)) {
      throw const FormatException('Unverified response');
    }
    final bytes = <int>[];
    await for (final chunk in r) {
      if (bytes.length + chunk.length > 256000) {
        throw const FormatException('Response size');
      }
      bytes.addAll(chunk);
    }
    return utf8.decode(bytes);
  }
}
