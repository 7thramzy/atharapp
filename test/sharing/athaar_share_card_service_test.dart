import 'dart:io';
import 'dart:ui' as ui;

import 'package:athaar/features/sharing/athaar_share_card_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory temporaryDirectory;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'athaar-share-card-test-',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getTemporaryDirectory') {
            return temporaryDirectory.path;
          }
          throw MissingPluginException('Unsupported method: ${call.method}');
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  group('AthaarShareCardService', () {
    const service = AthaarShareCardService();

    test('renders a shareable 1080px PNG in the temporary directory', () async {
      final file = await service.render(
        title: 'آية من القرآن الكريم',
        subtitle: 'سورة الفاتحة · الآية 1',
        body: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        footer: 'النص القرآني · أثَر',
      );

      expect(file.name, endsWith('.png'));
      expect(await File(file.path).exists(), isTrue);

      final bytes = await file.readAsBytes();
      expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);

      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        expect(frame.image.width, 1080);
        expect(frame.image.height, greaterThanOrEqualTo(1350));
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    });

    test(
      'supports Arabic metadata, reciter attribution and alternate themes',
      () async {
        final file = await service.render(
          title: 'آية من القرآن الكريم',
          subtitle: 'سورة البقرة · الآية 255',
          reciter: 'قارئ معتمد',
          source: 'Tanzil Project · tanzil.net · Uthmani v1.1',
          translationSource: 'مصدر ترجمة موثق',
          body: 'اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ',
          theme: ShareCardTheme.parchment,
        );

        final bytes = await file.readAsBytes();
        expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
        final codec = await ui.instantiateImageCodec(bytes);
        try {
          final frame = await codec.getNextFrame();
          expect(frame.image.width, 1080);
          expect(frame.image.height, greaterThanOrEqualTo(1350));
          frame.image.dispose();
        } finally {
          codec.dispose();
        }
      },
    );

    test(
      'expands the card height for long Arabic content instead of clipping it',
      () async {
        const shortBody = 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ';
        final longBody = List<String>.filled(
          28,
          'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ الرَّحْمَٰنِ الرَّحِيمِ',
        ).join(' ');

        final shortFile = await service.render(
          title: 'بطاقة قصيرة',
          body: shortBody,
        );
        final longFile = await service.render(
          title: 'بطاقة آيات طويلة',
          body: longBody,
        );

        Future<int> imageHeight(String path) async {
          final bytes = await File(path).readAsBytes();
          final codec = await ui.instantiateImageCodec(bytes);
          try {
            final frame = await codec.getNextFrame();
            final height = frame.image.height;
            frame.image.dispose();
            return height;
          } finally {
            codec.dispose();
          }
        }

        final shortHeight = await imageHeight(shortFile.path);
        final longHeight = await imageHeight(longFile.path);
        expect(longHeight, greaterThan(shortHeight));
      },
    );
  });
}
