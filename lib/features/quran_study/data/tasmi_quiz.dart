import 'tasmi_matcher.dart';

/// A local, text-backed verse-completion exercise.
class TasmiQuizQuestion {
  const TasmiQuizQuestion({
    required this.verseText,
    required this.prompt,
    required this.expectedCompletion,
  });

  final String verseText;
  final String prompt;
  final String expectedCompletion;

  factory TasmiQuizQuestion.fromVerse(
    String verseText, {
    int promptWordCount = 3,
  }) {
    final words = verseText.trim().split(RegExp(r'\s+'));
    if (words.length < 2) {
      throw ArgumentError.value(verseText, 'verseText', 'Verse is too short.');
    }
    final prefixLength = promptWordCount.clamp(1, words.length - 1).toInt();
    return TasmiQuizQuestion(
      verseText: verseText,
      prompt: words.take(prefixLength).join(' '),
      expectedCompletion: words.skip(prefixLength).join(' '),
    );
  }

  bool checkCompletion(String answer) {
    final expected = TasmiMatcher.normalizeArabic(expectedCompletion);
    final actual = TasmiMatcher.normalizeArabic(answer);
    return expected.isNotEmpty && expected == actual;
  }
}
