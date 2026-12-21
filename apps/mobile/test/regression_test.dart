import 'package:flutter_test/flutter_test.dart';
import 'package:dayleaf/domain.dart';
import 'package:dayleaf/local_tools.dart';
import 'package:dayleaf/vault.dart';
import 'week_test.dart' show item, setup;

void main() {
  test('Retinol supplied now beats a stale topic', () {
    expect(
      ingredientTopic('Which of my serums contains retinol?', [
        {'role': 'user', 'text': 'Is niacinamide good for me?'},
      ]),
      'retinol',
    );
  });
  test('The fourth serum can be the only listed match', () {
    final j = setup();
    j.data['products'] = [
      for (var n = 0; n < 4; n++)
        item('s$n', role: 'Serum')
          ..['label'] = n == 3 ? 'Salicylic Acid' : 'Glycerin',
    ];
    final result = LocalResult.read(
      LocalIntent.detect('Which of my serums contains salicylic acid?', []),
      j,
      'guest',
    );
    expect(result.lines.join(' '), contains('Bottle s3'));
    expect(result.lines.join(' '), contains('Listed'));
  });
  test(
    'Portable backup never retains private chat or memory',
    () async {
      final data = fresh();
      data['threads'] = [
        {
          'name': 'secret',
          'messages': [
            {'text': 'private'},
          ],
        },
      ];
      data['preferences'] = ['personal'];
      final restored = await restore(
        await backup(data, 'not a real password'),
        'not a real password',
      );
      expect(restored['threads'], isEmpty);
      expect(restored['preferences'], isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
