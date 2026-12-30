import 'package:flutter/material.dart';

import 'db/database_helper.dart';
import 'db/rare_site.dart';
import 'models/article_sort.dart';
import 'models/startup_shuffle.dart';
import 'models/app_site.dart';
import 'screens/splash_screen.dart';
import 'theme/app_themes.dart';
import 'theme/interface_style.dart';
import 'widgets/liquid_glass_motion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await rollRareSite();
  try {
    SortController.order.value = ArticleSort.fromName(
      await DatabaseHelper.instance.getMeta('article_sort'),
    );
  } catch (_) {}

  await ThemeController.load();
  await InterfaceStyleController.preference.load();
  await StartupShuffle.preference.load();
  StartupShuffle.active.value = StartupShuffle.preference.value;

  // Ограничиваем глобальный image cache: в архиве сотни изображений,
  // и бесконтрольное удержание декодированных bitmap особенно дорого на Android.
  PaintingBinding.instance.imageCache
    ..maximumSize = 250
    ..maximumSizeBytes = 64 << 20;

  runApp(const ArctoReaderApp());
}

/// Глобальный переключатель темы (светлая / тёмная).
class ThemeController {
  ThemeController._();
  static final ValueNotifier<ThemeMode> mode = ValueNotifier(ThemeMode.system);

  static Future<void> load() async {
    try {
      mode.value =
          switch (await DatabaseHelper.instance.getMeta('archive_theme_mode')) {
        'dark' => ThemeMode.dark,
        'light' => ThemeMode.light,
        _ => ThemeMode.system,
      };
    } catch (_) {
      mode.value = ThemeMode.system;
    }
  }

  static void toggle() {
    final dark = mode.value == ThemeMode.dark ||
        (mode.value == ThemeMode.system &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
    mode.value = dark ? ThemeMode.light : ThemeMode.dark;
    DatabaseHelper.instance
        .setMeta('archive_theme_mode', mode.value.name)
        .catchError((Object error) {
      debugPrint('Не удалось сохранить тему: $error');
    });
  }
}

class ArctoReaderApp extends StatelessWidget {
  const ArctoReaderApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<InterfaceStyle>(
        valueListenable: InterfaceStyleController.preference,
        builder: (context, style, _) => _buildStyled(context, style),
      );

  Widget _buildStyled(BuildContext context, InterfaceStyle style) {
    return ValueListenableBuilder<AppSite>(
      valueListenable: SiteController.current,
      builder: (context, site, _) {
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.mode,
          builder: (context, mode, _) {
            return MaterialApp(
              title: 'Арктогея. Читалка',
              builder: (context, child) => LiquidGlassMotion(
                  enabled: style == InterfaceStyle.glass, child: child!),
              debugShowCheckedModeBanner: false,
              theme: withInterfaceStyle(lightThemeFor(site), style),
              darkTheme: withInterfaceStyle(darkThemeFor(site), style),
              themeMode: mode,
              home: const SplashScreen(),
            );
          },
        );
      },
    );
  }
}
