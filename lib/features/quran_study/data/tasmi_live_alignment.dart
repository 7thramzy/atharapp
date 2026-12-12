import 'tasmi_matcher.dart';

enum TasmiLiveWordStatus { confirmed, current, provisional, pending, mismatch }

class TasmiLiveWordState {
  const TasmiLiveWordState({
    required this.expected,
    required this.recognized,
    required this.status,
  });

  final String expected;
  final String? recognized;
  final TasmiLiveWordStatus status;
}

/// Aligns rolling, overlapping ASR windows against the selected passage.
/// Audio is never accumulated: only a short transcript overlap is merged.
class TasmiLiveAlignment {
  TasmiLiveAlignment({required this.expectedText});

  final String expectedText;
  List<String> _recognizedTokens = [];
  List<int> _stableCounts = [];

  void reset() {
    _recognizedTokens = [];
    _stableCounts = [];
  }

  List<TasmiLiveWordState> update(
    String recognizedWindow, {
    bool utteranceFinal = false,
  }) {
    final incoming = _tokens(recognizedWindow);
    if (incoming.isEmpty) return const [];

    final expected = _tokens(expectedText);
    final displayExpected = _displayTokens();
    final isRestart =
        _recognizedTokens.length > 2 &&
        incoming.length + 1 < _recognizedTokens.length &&
        expected.length > 1 &&
        incoming.length > 1 &&
        incoming[0] == expected[0] &&
        incoming[1] == expected[1];
    if (isRestart) reset();

    var overlap = 0;
    final maxOverlap = _recognizedTokens.length < incoming.length
        ? _recognizedTokens.length
        : incoming.length;
    for (var size = maxOverlap; size > 0; size--) {
      var matches = true;
      for (var i = 0; i < size; i++) {
        if (_recognizedTokens[_recognizedTokens.length - size + i] !=
            incoming[i]) {
          matches = false;
          break;
        }
      }
      if (matches) {
        overlap = size;
        break;
      }
    }

    final merged = [..._recognizedTokens, ...incoming.skip(overlap)];
    final nextCounts = List<int>.generate(merged.length, (index) {
      if (index < _recognizedTokens.length &&
          _recognizedTokens[index] == merged[index]) {
        return _stableCounts[index] + 1;
      }
      return 1;
    });
    _recognizedTokens = merged;
    _stableCounts = nextCounts;

    final comparison = TasmiMatcher.compare(
      expectedText: expectedText,
      recognizedText: _recognizedTokens.join(' '),
    );
    final words = comparison.words;
    final lastRecognizedWordIndex = words.lastIndexWhere(
      (word) => word.recognized != null,
    );
    final lastMatchedIndex = words.lastIndexWhere(
      (word) => word.kind == TasmiWordMatchKind.matched,
    );
    var recognizedIndex = -1;
    var expectedIndex = -1;

    return List<TasmiLiveWordState>.generate(words.length, (index) {
      final word = words[index];
      if (word.kind != TasmiWordMatchKind.extra) expectedIndex++;
      if (word.recognized != null) recognizedIndex++;
      final wordIsStable =
          recognizedIndex >= 0 &&
          recognizedIndex < _stableCounts.length &&
          _stableCounts[recognizedIndex] >= 2;
      final isTrailingMissing =
          word.kind == TasmiWordMatchKind.missing &&
          index > lastRecognizedWordIndex;

      final status = isTrailingMissing
          ? TasmiLiveWordStatus.pending
          : switch (word.kind) {
              TasmiWordMatchKind.matched =>
                wordIsStable
                    ? TasmiLiveWordStatus.confirmed
                    : index == lastMatchedIndex
                    ? TasmiLiveWordStatus.current
                    : TasmiLiveWordStatus.provisional,
              TasmiWordMatchKind.substituted ||
              TasmiWordMatchKind.missing ||
              TasmiWordMatchKind.extra =>
                utteranceFinal
                    ? TasmiLiveWordStatus.mismatch
                    : TasmiLiveWordStatus.provisional,
            };
      final displayWord = word.kind == TasmiWordMatchKind.extra
          ? ''
          : expectedIndex < displayExpected.length
          ? displayExpected[expectedIndex]
          : word.expected;
      return TasmiLiveWordState(
        expected: displayWord,
        recognized: word.recognized,
        status: status,
      );
    }, growable: false);
  }

  List<String> _tokens(String value) =>
      TasmiMatcher.normalizeArabic(value)
          .split(' ')
          .where((word) => word.isNotEmpty)
          .toList(growable: false);

  List<String> _displayTokens() => expectedText
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .expand((word) {
        final count = _tokens(word).length;
        return List<String>.filled(count, word);
      })
      .toList(growable: false);
}
