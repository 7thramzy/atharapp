import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

/// A single player shared by the Quran study feature for the lifetime of the
/// root ProviderScope. Keeping it outside the screen state allows playback to
/// continue while the user navigates elsewhere in the app.
final quranAudioPlayerProvider = Provider<AudioPlayer>((ref) {
  final player = AudioPlayer();
  ref.onDispose(() {
    unawaited(player.dispose());
  });
  return player;
});
