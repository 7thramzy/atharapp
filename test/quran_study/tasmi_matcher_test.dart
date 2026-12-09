import 'package:athaar/features/quran_study/data/tasmi_matcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TasmiMatcher', () {
    test('normalizes Uthmani diacritics and alif variants', () {
      expect(
        TasmiMatcher.normalizeArabic('ٱلرَّحْمَٰنِ الرَّحِيمِ'),
        TasmiMatcher.normalizeArabic('الرحمن الرحيم'),
      );
    });

    test('aligns an exact transcript word by word', () {
      final result = TasmiMatcher.compare(
        expectedText: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        recognizedText: 'بسم الله الرحمن الرحيم',
      );

      expect(result.similarity, 1);
      expect(result.expectedWordCount, 4);
      expect(result.recognizedWordCount, 4);
      expect(result.substitutions, 0);
      expect(result.omissions, 0);
      expect(result.additions, 0);
      expect(
        result.words.every((word) => word.kind == TasmiWordMatchKind.matched),
        isTrue,
      );
    });

    test('reports a missing expected word', () {
      final result = TasmiMatcher.compare(
        expectedText: 'الحمد لله رب العالمين',
        recognizedText: 'الحمد لله العالمين',
      );

      expect(result.omissions, 1);
      expect(result.similarity, lessThan(1));
    });

    test('reports an extra recognized word', () {
      final result = TasmiMatcher.compare(
        expectedText: 'الحمد لله رب العالمين',
        recognizedText: 'الحمد لله رب العالمين زيادة',
      );

      expect(result.additions, 1);
      expect(result.similarity, lessThan(1));
    });

    test('returns an uncertain zero score for empty recognition', () {
      final result = TasmiMatcher.compare(
        expectedText: 'الحمد لله رب العالمين',
        recognizedText: '',
      );

      expect(result.similarity, 0);
      expect(result.recognizedWordCount, 0);
      expect(result.words, isEmpty);
    });

    test('ignores punctuation and common Uthmani marks', () {
      expect(
        TasmiMatcher.normalizeArabic('﴿ٱلْحَمْدُ لِلَّٰهِ﴾،'),
        TasmiMatcher.normalizeArabic('الحمد لله'),
      );
    });

    test('reports substitutions separately from omissions and additions', () {
      final result = TasmiMatcher.compare(
        expectedText: 'الحمد لله رب العالمين',
        recognizedText: 'الحمد لله ملك العالمين',
      );

      expect(result.substitutions, 1);
      expect(result.omissions, 0);
      expect(result.additions, 0);
      expect(
        result.words.map((word) => word.kind),
        contains(TasmiWordMatchKind.substituted),
      );
    });

    test('keeps the similarity bounded for longer noisy recognition', () {
      final result = TasmiMatcher.compare(
        expectedText: 'قل هو الله احد',
        recognizedText: 'قل هو الله احد ثم كلام اضافي كثير',
      );

      expect(result.similarity, inInclusiveRange(0, 1));
      expect(result.additions, greaterThan(0));
    });
  });
}
