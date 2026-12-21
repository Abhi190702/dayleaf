// Opt-in compatibility smoke test. Uses only the bundled public product names.
import '../lib/india_catalog.dart';

Future<void> main() async {
  final client = IndiaLookup();
  try {
    for (final host in indiaStores.keys) {
      final seed = indiaIndex.firstWhere((x)=>x.host==host);
      try {
        final variants=await client.search(host,topicFor(seed.name),exact:seed.handle);
        final first=variants.first;
        final image=first.image==null?0:(await client.picture(first)).length;
        print('$host · ${variants.length} variants · price in INR ${first.paise!=null} · ${image}B thumbnail');
      } catch(e) {
        print('$host · unavailable (${e.runtimeType})');
      }
    }
  } finally {
    client.close();
  }
}
