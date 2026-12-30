import 'package:flutter/material.dart';

import '../models/app_site.dart';

// --- Арктогея: тёплая винтажная палитра (пергамент/сепия). ---

const _arctoLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF6B3F26),
  onPrimary: Color(0xFFF3E9D2),
  secondary: Color(0xFF8B5A2B),
  onSecondary: Color(0xFFF3E9D2),
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFF7EFDD),
  onSurface: Color(0xFF2E2013),
);

const _arctoDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFD8B98A),
  onPrimary: Color(0xFF2E2013),
  secondary: Color(0xFFC08A52),
  onSecondary: Color(0xFF2E2013),
  error: Color(0xFFCF6679),
  onError: Colors.black,
  surface: Color(0xFF1E1610),
  onSurface: Color(0xFFEADFC8),
);

// --- :ЛЕНИН:: палитра сайта 1999 года — синие ссылки (#000088),
// бордовые посещённые (#770055), серые таблицы-навигация (#AAAAAA),
// зелёные и красные акценты заголовков. ---

const _leninLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF000088),
  onPrimary: Color(0xFFEFEFEF),
  secondary: Color(0xFF770055),
  onSecondary: Color(0xFFEFEFEF),
  error: Color(0xFFB00040),
  onError: Colors.white,
  surface: Color(0xFFD9D9D9),
  onSurface: Color(0xFF101010),
  outline: Color(0xFF5A5A6E),
);

const _leninDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF8FA8FF),
  onPrimary: Color(0xFF0B0B14),
  secondary: Color(0xFFE08ABF),
  onSecondary: Color(0xFF0B0B14),
  error: Color(0xFFFF6E8A),
  onError: Colors.black,
  surface: Color(0xFF14141C),
  onSurface: Color(0xFFDCDCDC),
  outline: Color(0xFF8A8AA0),
);

// --- Евгений ГОЛОВИН: палитра golovinfond.ru — чёрный фон, золотые
// панели rgba(250,190,50) и бордовые заголовки #AA1144. ---

const _golovinLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF8A1030),
  onPrimary: Color(0xFFFFE9A8),
  secondary: Color(0xFFCCAA00),
  onSecondary: Color(0xFF1A1206),
  error: Color(0xFFCD2626),
  onError: Colors.white,
  surface: Color(0xFFFABE32),
  onSurface: Color(0xFF2A1405),
  outline: Color(0xFF8A6A12),
);

const _golovinDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFFABE32),
  onPrimary: Color(0xFF1A1206),
  secondary: Color(0xFFE08A60),
  onSecondary: Color(0xFF1A1206),
  error: Color(0xFFFF7A6E),
  onError: Colors.black,
  surface: Color(0xFF120D06),
  onSurface: Color(0xFFF2DFA8),
  outline: Color(0xFF8A6A12),
);

// --- Россия-3: палитра rossia3.ru — чёрный фон, жёлтые заголовки #FFCE00
// и красные акценты. ---

const _rossia3Light = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF9A0F0F),
  onPrimary: Color(0xFFFFE9A8),
  secondary: Color(0xFFB88A00),
  onSecondary: Color(0xFF14110A),
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFF2E6C8),
  onSurface: Color(0xFF1B1710),
  outline: Color(0xFF8A7430),
);

const _rossia3Dark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFFFCE00),
  onPrimary: Color(0xFF14110A),
  secondary: Color(0xFFE06060),
  onSecondary: Color(0xFF14110A),
  error: Color(0xFFFF7A6E),
  onError: Colors.black,
  surface: Color(0xFF0C0C0C),
  onSurface: Color(0xFFF0E7CC),
  outline: Color(0xFF8A7430),
);

// --- Платон: мрамор и античная синь apoliteia.ru/plato. ---

const _platoLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF2F2B1F),
  onPrimary: Color(0xFFF6EACC),
  secondary: Color(0xFFB95E4A),
  onSecondary: Color(0xFFF6EACC),
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFF5E9C8),
  onSurface: Color(0xFF221D16),
  outline: Color(0xFF8D8A72),
);

const _platoDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFF2E2BD),
  onPrimary: Color(0xFF1A1713),
  secondary: Color(0xFFE79A83),
  onSecondary: Color(0xFF1A1713),
  error: Color(0xFFFF7A6E),
  onError: Colors.black,
  surface: Color(0xFF1D1A16),
  onSurface: Color(0xFFF0E5D0),
  outline: Color(0xFF726B5A),
);

ThemeData _buildTheme(ColorScheme scheme, String fontFamily, double radius) {
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    fontFamily: fontFamily,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primary.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.all(
        TextStyle(fontSize: 12, color: scheme.onSurface),
      ),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected
              ? scheme.primary
              : scheme.onSurface.withValues(alpha: 0.6),
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: scheme.outline),
      ),
    ),
    dividerColor: scheme.outline,
    listTileTheme: ListTileThemeData(
      textColor: scheme.onSurface,
      iconColor: scheme.primary,
    ),
  );
}

/// «Четвертая политическая теория»: серо-чёрная гамма обложки издания.
const _duginLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF14110F),
  onPrimary: Color(0xFFDCDAD3),
  secondary: Color(0xFF4A4843),
  onSecondary: Color(0xFFDCDAD3),
  error: Color(0xFF8A2018),
  onError: Colors.white,
  surface: Color(0xFFBDBBB3),
  onSurface: Color(0xFF14110F),
  outline: Color(0xFF6F6D66),
);

const _duginDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFD6D3CA),
  onPrimary: Color(0xFF14110F),
  secondary: Color(0xFF9B9890),
  onSecondary: Color(0xFF14110F),
  error: Color(0xFFE2705F),
  onError: Colors.black,
  surface: Color(0xFF1A1917),
  onSurface: Color(0xFFE4E1D9),
  outline: Color(0xFF55534E),
);

/// «Черный фронт»: чёрный фон, красный #FF0000 текст и рамки,
/// жёлтая бегущая строка schwarz-front.ru.
const _nbfLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFFCC0000),
  onPrimary: Colors.white,
  secondary: Color(0xFF000000),
  onSecondary: Color(0xFFFF0000),
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFFFFFFF),
  onSurface: Color(0xFF000000),
  outline: Color(0xFF990000),
);

const _nbfDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFFF0000),
  onPrimary: Colors.black,
  secondary: Color(0xFFFFFF00),
  onSecondary: Colors.black,
  error: Color(0xFFFF7A6E),
  onError: Colors.black,
  surface: Color(0xFF000000),
  onSurface: Color(0xFFFF2A2A),
  outline: Color(0xFF990000),
);

/// «Боевой устав»: красный переплёт с золотым тиснением.
const _bu3Light = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFFA8141C),
  onPrimary: Color(0xFFF3D98A),
  secondary: Color(0xFF8A6A12),
  onSecondary: Colors.white,
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFFFF8EC),
  onSurface: Color(0xFF2A0A0A),
  outline: Color(0xFFC9A64A),
);

const _bu3Dark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFE3C56A),
  onPrimary: Color(0xFF3A0508),
  secondary: Color(0xFFE0525A),
  onSecondary: Colors.black,
  error: Color(0xFFFF8A80),
  onError: Colors.black,
  surface: Color(0xFF2A0709),
  onSurface: Color(0xFFF2DFB0),
  outline: Color(0xFF8C6A1C),
);

/// «Элементы»: чёрная обложка elements.lenin.ru, золотой логотип #ECD00D,
/// серые подписи; в светлой теме — бордовые страницы номеров (#993333).
const _elementsLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF993333),
  onPrimary: Color(0xFFECD00D),
  secondary: Color(0xFF7A7A3D),
  onSecondary: Colors.white,
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFF6EEDC),
  onSurface: Color(0xFF1A0D0D),
  outline: Color(0xFF993333),
);

const _elementsDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFECD00D),
  onPrimary: Colors.black,
  secondary: Color(0xFFC85A5A),
  onSecondary: Colors.black,
  error: Color(0xFFFF7A6E),
  onError: Colors.black,
  surface: Color(0xFF0A0A0A),
  onSurface: Color(0xFFD6D6D6),
  outline: Color(0xFF7A7A3D),
);

/// «Евразийское движение»: синий #05558E и серо-голубой #B3BED3 med.org.ru,
/// золото восьмиконечной звезды.
const _medLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF05558E),
  onPrimary: Colors.white,
  secondary: Color(0xFFB8860B),
  onSecondary: Colors.white,
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFEEF1F6),
  onSurface: Color(0xFF0E1A26),
  outline: Color(0xFF05558E),
);

const _medDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFE3B341),
  onPrimary: Colors.black,
  secondary: Color(0xFF8DB4DA),
  onSecondary: Colors.black,
  error: Color(0xFFFF7A6E),
  onError: Colors.black,
  surface: Color(0xFF071A2C),
  onSurface: Color(0xFFD9E2EE),
  outline: Color(0xFF2D5F8A),
);

/// «Барсук»: белая страница детского журнала, красный логотип, зелёная трава.
const _barsukLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFFD01818),
  onPrimary: Colors.white,
  secondary: Color(0xFF3C8D2F),
  onSecondary: Colors.white,
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFFFFDF6),
  onSurface: Color(0xFF1A1A1A),
  outline: Color(0xFFD01818),
);

const _barsukDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFFF6B5B),
  onPrimary: Colors.black,
  secondary: Color(0xFF8BC34A),
  onSecondary: Colors.black,
  error: Color(0xFFFF7A6E),
  onError: Colors.black,
  surface: Color(0xFF16130E),
  onSurface: Color(0xFFEDE6DA),
  outline: Color(0xFF7A4B3A),
);

/// «End of the World News»: красная плашка и чёрный антиквенный шрифт.
const _eownLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFFC40000),
  onPrimary: Colors.white,
  secondary: Color(0xFF000000),
  onSecondary: Colors.white,
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFFFFFFF),
  onSurface: Color(0xFF000000),
  outline: Color(0xFFC40000),
);

const _eownDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFFF2B2B),
  onPrimary: Colors.black,
  secondary: Color(0xFFE0E0E0),
  onSecondary: Colors.black,
  error: Color(0xFFFF7A6E),
  onError: Colors.black,
  surface: Color(0xFF0A0000),
  onSurface: Color(0xFFE8E0E0),
  outline: Color(0xFF8A0000),
);

/// «Ур-Реалист»: лавандовый фон #AA99DD, ссылки #000088 и #770055.
const _urrealistLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF2A1B8C),
  onPrimary: Colors.white,
  secondary: Color(0xFF770055),
  onSecondary: Colors.white,
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFE6E0F5),
  onSurface: Color(0xFF14102A),
  outline: Color(0xFF000088),
);

const _urrealistDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFC3B4F2),
  onPrimary: Colors.black,
  secondary: Color(0xFFE07AB8),
  onSecondary: Colors.black,
  error: Color(0xFFFF7A6E),
  onError: Colors.black,
  surface: Color(0xFF17122B),
  onSurface: Color(0xFFE4DEF5),
  outline: Color(0xFF5B4B99),
);

final _ftLight = ColorScheme.fromSeed(
  seedColor: const Color(0xFF87561D),
  primary: const Color(0xFF834607),
  surface: const Color(0xFFFBF6E9),
  onSurface: const Color(0xFF292219),
);
final _ftDark = ColorScheme.fromSeed(
  brightness: Brightness.dark,
  seedColor: const Color(0xFFE7AF4A),
  primary: const Color(0xFFF9C45B),
  surface: const Color(0xFF181714),
  onSurface: const Color(0xFFEEE5D2),
);

const _apmwLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF705017),
  onPrimary: Color(0xFFFFF8E8),
  secondary: Color(0xFF7F4226),
  onSecondary: Colors.white,
  error: Color(0xFF9C2824),
  onError: Colors.white,
  surface: Color(0xFFF7F3E9),
  onSurface: Color(0xFF28231E),
  outline: Color(0xFF756956),
);

const _apmwDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFE7C986),
  onPrimary: Color(0xFF241E14),
  secondary: Color(0xFFDCAC86),
  onSecondary: Color(0xFF241E14),
  error: Color(0xFFFF918D),
  onError: Colors.black,
  surface: Color(0xFF1C1B19),
  onSurface: Color(0xFFF2ECDF),
  outline: Color(0xFFB5AB97),
);

double siteRadius(AppSite site) => switch (site) {
      AppSite.arcto => 12,
      AppSite.lenin => 10,
      AppSite.golovin => 14,
      AppSite.rossia3 => 8,
      AppSite.plato => 12,
      AppSite.dugin4pt => 6,
      AppSite.nbf => 2,
      AppSite.bu3 => 4,
      AppSite.elements => 0,
      AppSite.med => 2,
      AppSite.barsuk => 16,
      AppSite.eown => 0,
      AppSite.urrealist => 6,
      AppSite.apmw => 10,
      AppSite.ft => 3,
    };

String siteFontFamily(AppSite site) => switch (site) {
      AppSite.arcto => 'Georgia',
      AppSite.lenin => 'monospace',
      AppSite.golovin => 'serif',
      AppSite.rossia3 => 'Verdana',
      AppSite.plato => 'Times New Roman',
      AppSite.dugin4pt => 'Palatino',
      AppSite.nbf => 'monospace',
      AppSite.bu3 => 'serif',
      AppSite.elements => 'Arial',
      AppSite.med => 'Arial',
      AppSite.barsuk => 'Verdana',
      AppSite.eown => 'Times New Roman',
      AppSite.urrealist => 'serif',
      AppSite.apmw => 'Literata',
      AppSite.ft => 'Literata',
    };

ThemeData lightThemeFor(AppSite site) => _buildTheme(
      switch (site) {
        AppSite.arcto => _arctoLight,
        AppSite.lenin => _leninLight,
        AppSite.golovin => _golovinLight,
        AppSite.rossia3 => _rossia3Light,
        AppSite.plato => _platoLight,
        AppSite.dugin4pt => _duginLight,
        AppSite.nbf => _nbfLight,
        AppSite.bu3 => _bu3Light,
        AppSite.elements => _elementsLight,
        AppSite.med => _medLight,
        AppSite.barsuk => _barsukLight,
        AppSite.eown => _eownLight,
        AppSite.urrealist => _urrealistLight,
        AppSite.apmw => _apmwLight,
        AppSite.ft => _ftLight,
      },
      siteFontFamily(site),
      siteRadius(site),
    );

ThemeData darkThemeFor(AppSite site) => _buildTheme(
      switch (site) {
        AppSite.arcto => _arctoDark,
        AppSite.lenin => _leninDark,
        AppSite.golovin => _golovinDark,
        AppSite.rossia3 => _rossia3Dark,
        AppSite.plato => _platoDark,
        AppSite.dugin4pt => _duginDark,
        AppSite.nbf => _nbfDark,
        AppSite.bu3 => _bu3Dark,
        AppSite.elements => _elementsDark,
        AppSite.med => _medDark,
        AppSite.barsuk => _barsukDark,
        AppSite.eown => _eownDark,
        AppSite.urrealist => _urrealistDark,
        AppSite.apmw => _apmwDark,
        AppSite.ft => _ftDark,
      },
      siteFontFamily(site),
      siteRadius(site),
    );
