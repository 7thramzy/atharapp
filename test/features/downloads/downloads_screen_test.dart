import 'package:athaar/features/downloads/presentation/downloads_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'downloads hub lists only optional resource packs and keeps core Quran offline',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: DownloadsScreen()));
      await tester.pumpAndSettle();

      expect(find.textContaining('القرآن والأذكار مضمّن'), findsOneWidget);
      expect(find.text('تفسير الوجيز'), findsOneWidget);
      expect(find.text('ترجمات QuranEnc'), findsOneWidget);
      expect(find.text('التلاوات الصوتية'), findsOneWidget);
      expect(find.text('محرك التسميع Sherpa-ONNX'), findsOneWidget);
      expect(find.text('تنزيل القرآن'), findsNothing);
    },
  );
}
