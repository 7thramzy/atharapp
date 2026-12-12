import 'package:athaar/features/quran_study/data/tasmi_live_alignment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TasmiLiveAlignment', () {
    test(
      'continuous recitation confirms words only after consecutive frames',
      () {
        final alignment = TasmiLiveAlignment(
          expectedText: 'الحمد لله رب العالمين',
        );

        final first = alignment.update('الحمد لله');
        expect(
          first.where((word) => word.recognized != null).last.status,
          TasmiLiveWordStatus.current,
        );
        expect(first.first.status, TasmiLiveWordStatus.provisional);

        final second = alignment.update('الحمد لله');
        expect(
          second
              .where((word) => word.recognized != null)
              .map((word) => word.status),
          everyElement(TasmiLiveWordStatus.confirmed),
        );
      },
    );

    test('merges overlapping windows without duplicating shared words', () {
      final alignment = TasmiLiveAlignment(
        expectedText: 'الحمد لله رب العالمين',
      );

      alignment.update('الحمد لله رب');
      final result = alignment.update('لله رب العالمين');

      expect(
        result
            .where((word) => word.recognized != null)
            .map((word) => word.recognized),
        ['الحمد', 'لله', 'رب', 'العالمين'],
      );
    });

    test('preserves the original Uthmani tokens for display', () {
      final alignment = TasmiLiveAlignment(expectedText: 'ٱلْحَمْدُ لِلَّهِ');

      final result = alignment.update('الحمد لله');

      expect(
        result
            .where((word) => word.recognized != null)
            .map((word) => word.expected),
        ['ٱلْحَمْدُ', 'لِلَّهِ'],
      );
    });

    test('a long pause does not turn the unfinished suffix into omissions', () {
      final alignment = TasmiLiveAlignment(
        expectedText: 'الحمد لله رب العالمين',
      );

      final duringPause = alignment.update('الحمد لله');
      expect(
        duringPause.every(
          (word) => word.status != TasmiLiveWordStatus.mismatch,
        ),
        isTrue,
      );
    });

    test('restarting at the beginning resets stability history', () {
      final alignment = TasmiLiveAlignment(expectedText: 'قل هو الله احد');
      alignment.update('قل هو الله احد');
      final stable = alignment.update('قل هو الله احد');
      expect(
        stable.every((word) => word.status == TasmiLiveWordStatus.confirmed),
        isTrue,
      );

      final restarted = alignment.update('قل هو');
      final recognized = restarted.where((word) => word.recognized != null);
      expect(recognized.map((word) => word.recognized), ['قل', 'هو']);
      expect(recognized.last.status, TasmiLiveWordStatus.current);
      expect(recognized.first.status, TasmiLiveWordStatus.provisional);
    });

    test('keeps repeated similar words in their expected sequence', () {
      final alignment = TasmiLiveAlignment(expectedText: 'ربنا ربنا اغفر لنا');
      alignment.update('ربنا ربنا');
      final result = alignment.update('ربنا ربنا');

      expect(
        result
            .where((word) => word.recognized != null)
            .map((word) => word.expected),
        ['ربنا', 'ربنا'],
      );
      expect(
        result
            .where((word) => word.recognized != null)
            .map((word) => word.status),
        everyElement(TasmiLiveWordStatus.confirmed),
      );
    });

    test('unstable substitutions remain provisional until finalization', () {
      final alignment = TasmiLiveAlignment(
        expectedText: 'الحمد لله رب العالمين',
      );

      final provisional = alignment.update('الحمد لله ملك العالمين');
      expect(
        provisional.any((word) => word.status == TasmiLiveWordStatus.mismatch),
        isFalse,
      );

      final finalResult = alignment.update(
        'الحمد لله ملك العالمين',
        utteranceFinal: true,
      );
      expect(
        finalResult.any((word) => word.status == TasmiLiveWordStatus.mismatch),
        isTrue,
      );
    });
  });
}
