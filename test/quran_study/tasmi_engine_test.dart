import 'package:athaar/features/quran_study/data/tasmi_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('requires an app key before initializing the SDK', () async {
    final engine = TasmiEngine(key: '');

    expect(engine.isConfigured, isFalse);
    expect(engine.isReady, isFalse);
    await expectLater(engine.initialize(), throwsA(isA<StateError>()));

    await engine.close();
  });

  test('does not start a session before the model is ready', () async {
    final engine = TasmiEngine(key: '');

    await expectLater(engine.listen(), throwsA(isA<StateError>()));

    await engine.close();
  });
}
