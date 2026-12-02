import 'package:athaar/features/quran_study/data/quran_audio_player_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'offline recitation store is shared for the root container lifetime',
    () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final first = container.read(offlineRecitationStoreProvider);
      final second = container.read(offlineRecitationStoreProvider);

      expect(identical(first, second), isTrue);
    },
  );
}
