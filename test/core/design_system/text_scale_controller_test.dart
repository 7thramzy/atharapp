import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/core/design_system/text_scale_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.initializeDefaults();
  });

  tearDown(() async {
    await database.close();
  });

  test('stores a bounded text scale in existing app metadata', () async {
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
    );
    addTearDown(container.dispose);

    final controller = container.read(textScaleProvider.notifier);
    controller.setScale(1.25);

    expect(container.read(textScaleProvider), 1.25);
    expect(
      await database.readMetadata(TextScaleController.metadataKey),
      '1.25',
    );

    controller.setScale(2.0);
    expect(container.read(textScaleProvider), TextScaleController.maxScale);
  });

  test('restores a previously saved text scale', () async {
    await database.saveMetadata(
      key: TextScaleController.metadataKey,
      value: '1.35',
    );
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
    );
    addTearDown(container.dispose);

    container.read(textScaleProvider);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(textScaleProvider), 1.35);
  });
}
