import 'package:athaar/app/router/app_router.dart';
import 'package:athaar/core/design_system/athaar_theme.dart';
import 'package:athaar/core/design_system/theme_mode_controller.dart';
import 'package:athaar/core/design_system/text_scale_controller.dart';
import 'package:athaar/core/localization/locale_controller.dart';
import 'package:athaar/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AthaarApp extends ConsumerWidget {
  const AthaarApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final textScale = ref.watch(textScaleProvider);

    return MaterialApp.router(
      title: 'Athaar',
      debugShowCheckedModeBanner: false,
      theme: AthaarTheme.light,
      darkTheme: AthaarTheme.dark,
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: ref.watch(appRouterProvider),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
