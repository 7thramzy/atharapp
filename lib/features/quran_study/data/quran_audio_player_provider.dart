import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:athaar/features/quran_study/data/offline_recitation_store.dart';

/// A single player shared by the Quran study feature for the lifetime of the
/// root ProviderScope. Keeping it outside the screen state allows playback to
/// continue while the user navigates elsewhere in the app.
final quranAudioPlayerProvider = Provider<AudioPlayer>((ref) {
  final player = AudioPlayer(handleInterruptions: false);
  final subscriptions = <StreamSubscription<dynamic>>[];
  var disposed = false;

  // Stop playback on incoming calls/interruption and when headphones are
  // unplugged. Do not auto-resume after an interruption: the user stays in
  // control of resuming Quran playback.
  final isMobile =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (isMobile) {
    unawaited(() async {
      try {
        final session = await AudioSession.instance;
        final noisySubscription = session.becomingNoisyEventStream.listen((_) {
          unawaited(player.pause());
        });
        if (disposed) {
          unawaited(noisySubscription.cancel());
        } else {
          subscriptions.add(noisySubscription);
        }

        final interruptionSubscription = session.interruptionEventStream.listen(
          (event) {
            if (event.begin) unawaited(player.pause());
          },
        );
        if (disposed) {
          unawaited(interruptionSubscription.cancel());
        } else {
          subscriptions.add(interruptionSubscription);
        }
      } catch (_) {
        // Audio focus integration must never prevent ordinary playback.
      }
    }());
  }

  ref.onDispose(() {
    disposed = true;
    for (final subscription in subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(player.dispose());
  });
  return player;
});

/// One private recitation store for the lifetime of the root ProviderScope.
///
/// Keeping the HTTP client app-scoped means navigating away from the Quran
/// study screen does not close an in-flight user-requested download.
final offlineRecitationStoreProvider = Provider<OfflineRecitationStore>((ref) {
  final store = OfflineRecitationStore();
  ref.onDispose(store.close);
  return store;
});
