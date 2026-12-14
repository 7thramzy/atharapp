import 'package:flutter_test/flutter_test.dart';
import 'package:athaar/features/quran_study/data/tasmi_quiz.dart';

void main() {
  test('builds an offline completion prompt from the canonical verse text', () {
    final question = TasmiQuizQuestion.fromVerse(
      'يوم تجد كل نفس ما عملت من خير',
      promptWordCount: 3,
    );
    expect(question.prompt, 'يوم تجد كل');
    expect(question.expectedCompletion, 'نفس ما عملت من خير');
  });

  test(
    'checks the completion using the existing Arabic text normalization',
    () {
      final question = TasmiQuizQuestion.fromVerse(
        'يَوْمَ تَجِدُ كُلُّ نَفْسٍ مَّا عَمِلَتْ مِنْ خَيْرٍ',
        promptWordCount: 3,
      );
      expect(question.checkCompletion('نفس ما عملت من خير'), isTrue);
      expect(question.checkCompletion('نفس ما عملت من شر'), isFalse);
    },
  );

  test('rejects a one-word verse that cannot be completed', () {
    expect(() => TasmiQuizQuestion.fromVerse('الم'), throwsArgumentError);
  });
}
