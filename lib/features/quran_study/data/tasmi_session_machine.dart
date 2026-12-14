/// Pure-Dart state and visibility rules for an offline tasmi session.
///
/// This file intentionally has no Flutter, microphone, database, or Sherpa
/// dependencies so the session rules can be tested independently.
enum TasmiSessionPhase {
  idle,
  preparing,
  ready,
  recording,
  paused,
  reviewing,
  completed,
  failed,
}

enum TasmiWordVisibility { visible, masked, hinted }

class TasmiWordPresentation {
  const TasmiWordPresentation({required this.source, required this.visibility});

  final String source;
  final TasmiWordVisibility visibility;

  String get display => switch (visibility) {
    TasmiWordVisibility.visible => source,
    TasmiWordVisibility.masked => '',
    TasmiWordVisibility.hinted =>
      source.isEmpty ? '' : String.fromCharCode(source.runes.first),
  };
}

class TasmiSessionMachine {
  TasmiSessionPhase _phase = TasmiSessionPhase.idle;
  TasmiSessionPhase get phase => _phase;

  void prepare() {
    if (_phase != TasmiSessionPhase.idle &&
        _phase != TasmiSessionPhase.failed) {
      throw StateError('Cannot prepare a session from $_phase.');
    }
    _phase = TasmiSessionPhase.preparing;
  }

  void ready() {
    if (_phase != TasmiSessionPhase.preparing) {
      throw StateError('A session must be preparing before it is ready.');
    }
    _phase = TasmiSessionPhase.ready;
  }

  void start() {
    if (_phase != TasmiSessionPhase.ready &&
        _phase != TasmiSessionPhase.paused) {
      throw StateError('A session can only start from ready or paused.');
    }
    _phase = TasmiSessionPhase.recording;
  }

  void pause() {
    if (_phase != TasmiSessionPhase.recording) return;
    _phase = TasmiSessionPhase.paused;
  }

  void review() {
    if (_phase != TasmiSessionPhase.recording &&
        _phase != TasmiSessionPhase.paused) {
      throw StateError('Only an active session can enter review.');
    }
    _phase = TasmiSessionPhase.reviewing;
  }

  void complete() {
    if (_phase != TasmiSessionPhase.reviewing &&
        _phase != TasmiSessionPhase.ready) {
      throw StateError('A session must be reviewed before completion.');
    }
    _phase = TasmiSessionPhase.completed;
  }

  void fail() => _phase = TasmiSessionPhase.failed;

  void reset() => _phase = TasmiSessionPhase.idle;

  static List<TasmiWordPresentation> presentWords(
    String text, {
    required int revealedWordCount,
    bool revealAll = false,
    bool hintNext = false,
  }) {
    final words = text.trim().split(RegExp(r'\s+'));
    if (text.trim().isEmpty) return const [];
    return List<TasmiWordPresentation>.generate(words.length, (index) {
      final visibility = revealAll || index < revealedWordCount
          ? TasmiWordVisibility.visible
          : hintNext && index == revealedWordCount
          ? TasmiWordVisibility.hinted
          : TasmiWordVisibility.masked;
      return TasmiWordPresentation(
        source: words[index],
        visibility: visibility,
      );
    }, growable: false);
  }
}
