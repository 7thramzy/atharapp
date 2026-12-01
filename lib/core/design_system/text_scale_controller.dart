import 'dart:async';

import 'package:athaar/core/database/database_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final textScaleProvider = NotifierProvider<TextScaleController, double>(
  TextScaleController.new,
);

class TextScaleController extends Notifier<double> {
  static const metadataKey = 'accessibility_text_scale';
  static const minScale = 0.85;
  static const maxScale = 1.5;

  @override
  double build() {
    unawaited(_restore());
    return 1.0;
  }

  Future<void> _restore() async {
    final database = ref.read(appDatabaseProvider);
    final stored = await database.readMetadata(metadataKey);
    if (!ref.mounted || stored == null) return;

    final parsed = double.tryParse(stored);
    if (parsed == null || !parsed.isFinite) return;
    state = parsed.clamp(minScale, maxScale).toDouble();
  }

  void setScale(double value) {
    final scale = value.clamp(minScale, maxScale).toDouble();
    state = scale;
    unawaited(
      ref.read(appDatabaseProvider).saveMetadata(
        key: metadataKey,
        value: scale.toStringAsFixed(2),
      ),
    );
  }
}
