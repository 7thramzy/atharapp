import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shared action tile invokes its action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AthaarActionTile(
            icon: Icons.book_outlined,
            title: 'القرآن الكريم',
            subtitle: 'قراءة وتدبر',
            onTap: () => tapped = true,
          ),
        ),
      ),
    );
    expect(find.text('القرآن الكريم'), findsOneWidget);
    await tester.tap(find.text('القرآن الكريم'));
    expect(tapped, isTrue);
  });

  testWidgets('section card displays its shared heading', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AthaarSectionCard(
            title: 'المظهر',
            icon: Icons.palette_outlined,
            child: Text('خيارات المظهر'),
          ),
        ),
      ),
    );
    expect(find.text('المظهر'), findsOneWidget);
    expect(find.text('خيارات المظهر'), findsOneWidget);
  });

  testWidgets('main navigation uses distinct, accurate destinations', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox.expand(),
          bottomNavigationBar: AthaarNavigationBar(selectedIndex: 0),
        ),
      ),
    );
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('القرآن'), findsOneWidget);
    expect(find.text('المزيد'), findsOneWidget);
    expect(find.text('الأذكار'), findsNothing);
    expect(find.text('الحفظ'), findsNothing);
    expect(find.text('أثري'), findsNothing);
    expect(find.text('المفضلة'), findsNothing);
    expect(find.text('حسابي'), findsNothing);
  });
}
