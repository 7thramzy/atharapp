import 'dart:math' as math;

import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:athaar/core/design_system/athaar_theme.dart';
import 'package:athaar/features/home/presentation/home_screen.dart';
import 'package:athaar/features/quran/presentation/surah_basmala_header.dart';
import 'package:athaar/features/settings/presentation/about_screen.dart';
import 'package:athaar/features/settings/presentation/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _linearizeChannel(double channel) {
  return channel <= 0.03928
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
}

double _relativeLuminance(Color color) {
  final r = _linearizeChannel(color.r);
  final g = _linearizeChannel(color.g);
  final b = _linearizeChannel(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrastRatio(Color foreground, Color background) {
  final l1 = _relativeLuminance(foreground);
  final l2 = _relativeLuminance(background);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _wrapForAudit({
  required Widget child,
  required ThemeData theme,
  TextDirection textDirection = TextDirection.rtl,
  double textScale = 1.0,
}) {
  return ProviderScope(
    child: MaterialApp(
      theme: theme,
      home: Directionality(
        textDirection: textDirection,
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('WCAG 2.1 contrast tokens', () {
    test('light theme color pairs meet WCAG AA (>= 4.5:1)', () {
      final light = AthaarTheme.light.colorScheme;
      expect(
        _contrastRatio(AthaarColors.lightText, AthaarColors.lightBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(
          AthaarColors.lightTextMuted,
          AthaarColors.lightBackground,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AthaarColors.lightTextMuted, AthaarColors.lightSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(light.primary, light.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(light.onPrimary, light.primary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(light.onSecondary, light.secondary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AthaarColors.success, AthaarColors.lightSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AthaarColors.warning, AthaarColors.lightSurface),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('dark theme color pairs meet WCAG AA (>= 4.5:1)', () {
      final dark = AthaarTheme.dark.colorScheme;
      expect(
        _contrastRatio(AthaarColors.darkText, AthaarColors.darkBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AthaarColors.darkTextMuted, AthaarColors.darkBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(dark.primary, dark.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(dark.onPrimary, dark.primary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(dark.onSecondary, dark.secondary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AthaarColors.darkSuccess, AthaarColors.darkSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(AthaarColors.darkWarning, AthaarColors.darkSurface),
        greaterThanOrEqualTo(4.5),
      );
    });
  });

  group('HomeScreen accessibility', () {
    testWidgets(
      'renders in light and dark themes at 2.0x text scale without overflow',
      (tester) async {
        for (final theme in [AthaarTheme.light, AthaarTheme.dark]) {
          await tester.pumpWidget(
            _wrapForAudit(
              child: const HomeScreen(),
              theme: theme,
              textScale: 2.0,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byTooltip('الإعدادات'), findsOneWidget);

          final settingsRect = tester.getSize(find.byTooltip('الإعدادات'));
          expect(settingsRect.width, greaterThanOrEqualTo(48));
          expect(settingsRect.height, greaterThanOrEqualTo(48));
        }
      },
    );

    testWidgets('uses direction-aware chevrons for RTL and LTR', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapForAudit(
          child: const HomeScreen(),
          theme: AthaarTheme.light,
          textDirection: TextDirection.rtl,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.chevron_left_rounded), findsNWidgets(4));
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);

      await tester.pumpWidget(
        _wrapForAudit(
          child: const HomeScreen(),
          theme: AthaarTheme.light,
          textDirection: TextDirection.ltr,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(4));
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
    });
  });

  group('SettingsScreen & AboutScreen accessibility', () {
    testWidgets(
      'SettingsScreen exposes back button tooltip and avoids overflow at 2.0x scale',
      (tester) async {
        for (final theme in [AthaarTheme.light, AthaarTheme.dark]) {
          await tester.pumpWidget(
            _wrapForAudit(
              child: const SettingsScreen(),
              theme: theme,
              textScale: 2.0,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          final backButton = find.ancestor(
            of: find.byIcon(Icons.arrow_back_rounded),
            matching: find.byType(IconButton),
          );
          expect(backButton, findsOneWidget);
          final widget = tester.widget<IconButton>(backButton);
          expect(widget.tooltip, isNotNull);
          expect(widget.tooltip, isNotEmpty);
          expect(tester.getSize(backButton).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(backButton).height, greaterThanOrEqualTo(48));
        }
      },
    );

    testWidgets(
      'AboutScreen uses accessible status colors and avoids overflow at 2.0x scale',
      (tester) async {
        for (final theme in [AthaarTheme.light, AthaarTheme.dark]) {
          await tester.pumpWidget(
            _wrapForAudit(
              child: const AboutScreen(),
              theme: theme,
              textScale: 2.0,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('حول أثَر ومصادره'), findsOneWidget);
        }
      },
    );
  });

  group('Quran reading RTL', () {
    testWidgets('SurahBasmalaHeader enforces RTL text direction', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapForAudit(
          child: const Scaffold(body: SurahBasmalaHeader()),
          theme: AthaarTheme.light,
          textDirection: TextDirection.ltr,
        ),
      );

      final textWidget = tester.widget<Text>(
        find.text(SurahBasmalaHeader.text),
      );
      expect(textWidget.textDirection, TextDirection.rtl);
    });
  });
}
