// Opt-in compatibility smoke test. Uses only the bundled public product names.
import 'dart:io';
import 'package:dayleaf/india_catalog.dart';

Future<void> main(List<String> args) async {
  final client = IndiaLookup();
  try {
    if (args.contains('--photos-only')) {
      final checked = <String>{};
      for (final item in indiaIndex) {
        final image = item.image;
        if (image == null || !checked.add(image.host)) continue;
        try {
          final bytes = await client.picture(item);
          stdout.writeln(
            '${item.brand} · directory thumbnail ${bytes.length} bytes',
          );
        } catch (e) {
          stdout.writeln(
            '${item.brand} · thumbnail unavailable (${e.runtimeType})',
          );
        }
      }
      return;
    }
    for (final host in indiaStores.keys) {
      final seed = indiaIndex.firstWhere((x) => x.host == host);
      try {
        final variants = await client.search(
          host,
          topicFor(seed.name),
          exact: seed.handle,
        );
        final first = variants.first;
        final image = first.image == null
            ? 0
            : (await client.picture(first)).length;
        stdout.writeln(
          '$host · ${variants.length} variants · price in INR ${first.paise != null} · ${image}B thumbnail',
        );
      } catch (e) {
        stdout.writeln(
          '$host · unavailable (${e is FormatException ? e.message : e.runtimeType})',
        );
      }
    }
  } finally {
    client.close();
  }
}
