import 'dart:io';
import 'package:dayleaf/lookup.dart';

Future<void> main() async {
  for (final term in ['acne', 'hair loss', 'Pacific Ocean', 'Niacinamide']) {
    final request = LookupReview(term, 'synthetic', 1, DateTime.now());
    final clock = Stopwatch()..start();
    try {
      final result = await PublicSearch().once(
        request,
        owner: 'synthetic',
        session: 1,
        term: term,
        enabled: true,
        approved: true,
      );
      stdout.writeln(
        '${request.url.host} · 200 · ${result.title} · ${result.url} · ${clock.elapsedMilliseconds}ms · ${result.excerpt.length} characters',
      );
    } catch (e) {
      exitCode = 1;
      stdout.writeln('${request.url.host} · $term · ${e.runtimeType}');
    }
    await Future<void>.delayed(const Duration(seconds: 2));
  }
}
