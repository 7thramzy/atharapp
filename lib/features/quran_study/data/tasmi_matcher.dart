class TasmiWordComparison {
  const TasmiWordComparison({
    required this.expected,
    required this.recognized,
    required this.kind,
  });

  final String expected;
  final String? recognized;
  final TasmiWordMatchKind kind;
}

enum TasmiWordMatchKind { matched, substituted, missing, extra }

class TasmiComparison {
  const TasmiComparison({
    required this.words,
    required this.similarity,
    required this.expectedWordCount,
    required this.recognizedWordCount,
  });

  final List<TasmiWordComparison> words;
  final double similarity;
  final int expectedWordCount;
  final int recognizedWordCount;

  int get substitutions =>
      words.where((word) => word.kind == TasmiWordMatchKind.substituted).length;
  int get omissions =>
      words.where((word) => word.kind == TasmiWordMatchKind.missing).length;
  int get additions =>
      words.where((word) => word.kind == TasmiWordMatchKind.extra).length;
}

/// Text-only alignment. This is not a Tajweed, makharij, or religious assessment.
class TasmiMatcher {
  static String normalizeArabic(String value) {
    return value
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
        .replaceAll('ـ', '')
        .replaceAll('ٱ', 'ا')
        .replaceAll(RegExp(r'[أإآٲٳٵ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(RegExp(r'[^\u0621-\u064A\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static TasmiComparison compare({
    required String expectedText,
    required String recognizedText,
  }) {
    final expected = normalizeArabic(expectedText)
        .split(' ')
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    final recognized = normalizeArabic(recognizedText)
        .split(' ')
        .where((word) => word.isNotEmpty)
        .toList(growable: false);

    if (expected.isEmpty || recognized.isEmpty) {
      return TasmiComparison(
        words: const [],
        similarity: 0,
        expectedWordCount: expected.length,
        recognizedWordCount: recognized.length,
      );
    }

    final rows = expected.length + 1;
    final columns = recognized.length + 1;
    final distance = List.generate(rows, (_) => List<int>.filled(columns, 0));
    final back = List.generate(rows, (_) => List<int>.filled(columns, 0));

    for (var i = 1; i < rows; i++) {
      distance[i][0] = i;
      back[i][0] = 1; // missing expected word
    }
    for (var j = 1; j < columns; j++) {
      distance[0][j] = j;
      back[0][j] = 2; // extra recognized word
    }

    for (var i = 1; i < rows; i++) {
      for (var j = 1; j < columns; j++) {
        final same = expected[i - 1] == recognized[j - 1];
        final diagonal = distance[i - 1][j - 1] + (same ? 0 : 1);
        final missing = distance[i - 1][j] + 1;
        final extra = distance[i][j - 1] + 1;
        final best = [diagonal, missing, extra].reduce((a, b) => a < b ? a : b);
        distance[i][j] = best;
        back[i][j] = best == diagonal
            ? 0
            : best == missing
            ? 1
            : 2;
      }
    }

    final aligned = <TasmiWordComparison>[];
    var i = expected.length;
    var j = recognized.length;
    while (i > 0 || j > 0) {
      final move = i == 0
          ? 2
          : j == 0
          ? 1
          : back[i][j];
      if (move == 0) {
        final same = expected[i - 1] == recognized[j - 1];
        aligned.add(
          TasmiWordComparison(
            expected: expected[i - 1],
            recognized: recognized[j - 1],
            kind: same
                ? TasmiWordMatchKind.matched
                : TasmiWordMatchKind.substituted,
          ),
        );
        i--;
        j--;
      } else if (move == 1) {
        aligned.add(
          TasmiWordComparison(
            expected: expected[i - 1],
            recognized: null,
            kind: TasmiWordMatchKind.missing,
          ),
        );
        i--;
      } else {
        aligned.add(
          TasmiWordComparison(
            expected: '',
            recognized: recognized[j - 1],
            kind: TasmiWordMatchKind.extra,
          ),
        );
        j--;
      }
    }

    final maxLength = expected.length > recognized.length
        ? expected.length
        : recognized.length;
    final similarity =
        (1 - distance[expected.length][recognized.length] / maxLength)
            .clamp(0.0, 1.0)
            .toDouble();

    return TasmiComparison(
      words: aligned.reversed.toList(growable: false),
      similarity: similarity,
      expectedWordCount: expected.length,
      recognizedWordCount: recognized.length,
    );
  }
}
