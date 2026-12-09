import 'package:flutter_test/flutter_test.dart';
import 'package:gestura/core/recognition/text_to_sign_engine.dart';
import 'package:gestura/core/seed_words.dart';

void main() {
  group('buildTextToSignPlan', () {
    test('mengembalikan rencana kosong untuk input kosong', () {
      final plan = buildTextToSignPlan('   ', kSeedWords);
      expect(plan.isEmpty, isTrue);
      expect(plan.steps, isEmpty);
    });

    test('mencocokkan frasa multi-kata lebih dulu sebelum kata tunggal', () {
      final plan = buildTextToSignPlan('Di mana, terima kasih!', kSeedWords);
      expect(plan.matchedWordCount, 2);
      expect(plan.spelledWordCount, 0);
      expect(plan.steps.map((s) => s.displayLabel).toList(), [
        'Di mana',
        'Terima Kasih',
      ]);
      expect(plan.steps.every((s) => !s.isFingerspelled), isTrue);
    });

    test('mengeja kata yang belum ada di kamus menjadi huruf A-Z', () {
      final plan = buildTextToSignPlan('Tolong Budi', kSeedWords);
      expect(plan.matchedWordCount, 1);
      expect(plan.spelledWordCount, 1);
      expect(plan.steps.map((s) => s.displayLabel).toList(), [
        'Tolong',
        'B',
        'U',
        'D',
        'I',
      ]);
      expect(plan.steps.first.isFingerspelled, isFalse);
      for (final step in plan.steps.skip(1)) {
        expect(step.isFingerspelled, isTrue);
        expect(step.sourceWord, 'budi');
        expect(step.word, isNotNull);
        expect(step.howTo, isNotEmpty);
      }
    });
  });
}
