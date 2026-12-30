import 'package:flutter/material.dart';

import '../db/database_helper.dart';

enum InterfaceStyle { classic, glass }

class InterfaceStylePreference extends ValueNotifier<InterfaceStyle> {
  final Future<String?> Function() read;
  final Future<void> Function(String) write;
  Future<void> _pending = Future<void>.value();

  InterfaceStylePreference({required this.read, required this.write})
      : super(InterfaceStyle.classic);

  Future<void> load() async {
    try {
      value = await read() == 'glass'
          ? InterfaceStyle.glass
          : InterfaceStyle.classic;
    } catch (_) {
      value = InterfaceStyle.classic;
    }
  }

  Future<void> select(InterfaceStyle style) {
    final previous = value;
    value = style;
    final operation = _pending.then((_) => write(style.name));
    _pending = operation.catchError((Object _) {});
    return operation.catchError((Object error) {
      if (value == style) value = previous;
      throw error;
    });
  }
}

class InterfaceStyleController {
  static final preference = InterfaceStylePreference(
    read: () async =>
        await DatabaseHelper.instance
            .getMeta('interface_style_classic_restore_v1') ??
        (const bool.fromEnvironment('ARCTO_GLASS_PREVIEW')
            ? 'glass'
            : 'classic'),
    write: (value) => DatabaseHelper.instance
        .setMeta('interface_style_classic_restore_v1', value),
  );
}

@immutable
class GlassAppearance extends ThemeExtension<GlassAppearance> {
  final bool enabled;
  const GlassAppearance({required this.enabled});
  @override
  GlassAppearance copyWith({bool? enabled}) =>
      GlassAppearance(enabled: enabled ?? this.enabled);
  @override
  GlassAppearance lerp(covariant GlassAppearance? other, double t) =>
      t < .5 ? this : other ?? this;
}

bool usesGlass(BuildContext context) =>
    Theme.of(context).extension<GlassAppearance>()?.enabled ?? false;

ThemeData withInterfaceStyle(ThemeData base, InterfaceStyle style) {
  final glass = style == InterfaceStyle.glass;
  final themed = base.copyWith(extensions: [
    ...base.extensions.values.where((e) => e is! GlassAppearance),
    GlassAppearance(enabled: glass)
  ]);
  if (!glass) return themed;
  final colors = base.colorScheme;
  final dark = base.brightness == Brightness.dark;
  final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide(color: colors.onSurface.withValues(alpha: .15)));
  return themed.copyWith(
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: colors.surface.withValues(alpha: dark ? .84 : .8),
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
    ),
    navigationBarTheme: base.navigationBarTheme.copyWith(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: colors.primary.withValues(alpha: dark ? .28 : .13)),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: colors.surface.withValues(alpha: dark ? .5 : .42),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
            borderSide: BorderSide(color: colors.primary, width: 2)),
        errorBorder: border.copyWith(
            borderSide: BorderSide(color: colors.error, width: 1.5)),
        focusedErrorBorder: border.copyWith(
            borderSide: BorderSide(color: colors.error, width: 2)),
        disabledBorder: border.copyWith(
            borderSide:
                BorderSide(color: colors.onSurface.withValues(alpha: .08)))),
    chipTheme: base.chipTheme.copyWith(
        labelStyle:
            base.textTheme.labelLarge?.copyWith(color: colors.onSurface),
        secondaryLabelStyle:
            base.textTheme.labelLarge?.copyWith(color: colors.onSurface),
        checkmarkColor: colors.onSurface,
        backgroundColor: colors.surface.withValues(alpha: .7),
        selectedColor: colors.primary.withValues(alpha: .2),
        side: BorderSide(color: colors.onSurface.withValues(alpha: .15)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    cardTheme: base.cardTheme.copyWith(
        color: colors.surface.withValues(alpha: .72),
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: colors.onSurface.withValues(alpha: .12)))),
  );
}
