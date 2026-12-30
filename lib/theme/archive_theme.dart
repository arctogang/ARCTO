import 'package:flutter/material.dart';

@immutable
class ArchiveAppearance extends ThemeExtension<ArchiveAppearance> {
  final bool enabled;
  const ArchiveAppearance({this.enabled = true});
  @override
  ArchiveAppearance copyWith({bool? enabled}) =>
      ArchiveAppearance(enabled: enabled ?? this.enabled);
  @override
  ArchiveAppearance lerp(covariant ArchiveAppearance? other, double t) =>
      t < .5 ? this : other ?? this;
}

bool usesArchive(BuildContext context) =>
    Theme.of(context).extension<ArchiveAppearance>()?.enabled ?? false;

abstract final class ArchiveTokens {
  static const gutter = 20.0;
  static const gap = 12.0;
  static const radius = 24.0;
  static const motion = Duration(milliseconds: 180);
  static Color signal(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFFFD600)
          : const Color(0xFF967000);
}

ThemeData archiveTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = Color(dark ? 0xFF000000 : 0xFFF2F2EE);
  final card = Color(dark ? 0xFF101012 : 0xFFE8E8E4);
  final panel = Color(dark ? 0xFF19191C : 0xFFDEDEDA);
  final text = Color(dark ? 0xFFF5F5F5 : 0xFF111111);
  final muted = Color(dark ? 0xFF99999F : 0xFF606064);
  final line = Color(dark ? 0xFF28282C : 0xFFD0D0CC);
  final signal = Color(dark ? 0xFFFFD600 : 0xFF967000);
  final scheme = ColorScheme(
      brightness: brightness,
      primary: signal,
      onPrimary: Colors.black,
      secondary: signal,
      onSecondary: Colors.black,
      error: signal,
      onError: Colors.black,
      surface: background,
      onSurface: text,
      onSurfaceVariant: muted,
      surfaceContainer: card,
      surfaceContainerLow: card,
      surfaceContainerHigh: panel,
      surfaceContainerHighest: panel,
      outline: muted,
      outlineVariant: line);
  final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: line));
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    fontFamily: 'Inter',
    extensions: const [ArchiveAppearance()],
    textTheme: TextTheme(
        headlineLarge: TextStyle(
            fontSize: 32,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.2,
            color: text),
        headlineMedium: TextStyle(
            fontSize: 28,
            height: 34 / 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -.8,
            color: text),
        headlineSmall: TextStyle(
            fontSize: 24,
            height: 1.25,
            fontWeight: FontWeight.w600,
            letterSpacing: -.5,
            color: text),
        titleLarge: TextStyle(
            fontSize: 20,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: text),
        bodyLarge: TextStyle(fontSize: 16, height: 22 / 16, color: text),
        bodyMedium: TextStyle(fontSize: 14, height: 1.5, color: text),
        labelSmall: TextStyle(
            fontFamily: 'IBM Plex Mono',
            fontSize: 11,
            height: 1.5,
            letterSpacing: 1,
            color: muted),
        bodySmall: TextStyle(
            fontFamily: 'IBM Plex Mono',
            fontSize: 12,
            height: 16 / 12,
            color: muted)),
    appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 64),
    cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
    iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)).copyWith(
            side: WidgetStateProperty.resolveWith((states) =>
                states.contains(WidgetState.focused)
                    ? BorderSide(color: signal, width: 2)
                    : null))),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            backgroundColor: signal,
            foregroundColor: Colors.black,
            minimumSize: const Size(48, 52),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w600))),
    inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        border: border,
        enabledBorder: border,
        focusedBorder:
            border.copyWith(borderSide: BorderSide(color: text, width: 2)),
        contentPadding: const EdgeInsets.all(16),
        hintStyle: TextStyle(color: muted)),
    chipTheme: ChipThemeData(
        backgroundColor: card,
        selectedColor: signal,
        secondarySelectedColor: signal,
        labelStyle: TextStyle(color: text, fontFamily: 'Inter'),
        secondaryLabelStyle:
            const TextStyle(color: Colors.black, fontFamily: 'Inter'),
        checkmarkColor: Colors.black,
        side: BorderSide.none,
        padding: const EdgeInsets.all(8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    navigationBarTheme: NavigationBarThemeData(
        backgroundColor: background,
        indicatorColor: signal,
        surfaceTintColor: Colors.transparent,
        height: 72,
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? Colors.black : muted)),
        labelTextStyle: WidgetStatePropertyAll(
            TextStyle(color: text, fontSize: 10, fontWeight: FontWeight.w500))),
    navigationRailTheme: NavigationRailThemeData(
        backgroundColor: background,
        indicatorColor: signal,
        selectedIconTheme: const IconThemeData(color: Colors.black),
        unselectedIconTheme: IconThemeData(color: muted)),
    sliderTheme: SliderThemeData(
        activeTrackColor: signal,
        inactiveTrackColor: line,
        thumbColor: signal,
        trackHeight: 2),
    progressIndicatorTheme:
        ProgressIndicatorThemeData(color: signal, linearTrackColor: line),
    dialogTheme: DialogThemeData(
        backgroundColor: card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true),
    splashFactory: InkRipple.splashFactory,
  );
}
