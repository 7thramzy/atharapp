import 'package:flutter_test/flutter_test.dart';
import 'package:athaar/features/quran_study/data/tasmi_session_machine.dart';

void main() {
  group('TasmiSessionMachine', () {
    test('enforces the preparation, recording, review, completion flow', () {
      final machine = TasmiSessionMachine();
      machine.prepare();
      expect(machine.phase, TasmiSessionPhase.preparing);
      machine.ready();
      machine.start();
      expect(machine.phase, TasmiSessionPhase.recording);
      machine.pause();
      expect(machine.phase, TasmiSessionPhase.paused);
      machine.start();
      machine.review();
      expect(machine.phase, TasmiSessionPhase.reviewing);
      machine.complete();
      expect(machine.phase, TasmiSessionPhase.completed);
    });

    test('rejects invalid state transitions', () {
      final machine = TasmiSessionMachine();
      expect(machine.start, throwsStateError);
      machine.prepare();
      expect(machine.complete, throwsStateError);
    });

    test('masks upcoming words and reveals a single-word hint', () {
      final words = TasmiSessionMachine.presentWords(
        'الحمد لله رب العالمين',
        revealedWordCount: 2,
        hintNext: true,
      );
      expect(words.map((word) => word.visibility).toList(), [
        TasmiWordVisibility.visible,
        TasmiWordVisibility.visible,
        TasmiWordVisibility.hinted,
        TasmiWordVisibility.masked,
      ]);
      expect(words[2].display, 'ر');
      expect(words[3].display, isEmpty);
    });

    test('temporarily reveals all words without mutating the source', () {
      const source = 'قل أعوذ برب الفلق';
      final words = TasmiSessionMachine.presentWords(
        source,
        revealedWordCount: 1,
        revealAll: true,
      );
      expect(words.map((word) => word.display).join(' '), source);
      expect(
        TasmiSessionMachine.presentWords(
          source,
          revealedWordCount: 1,
        )[1].display,
        isEmpty,
      );
    });
  });
}
