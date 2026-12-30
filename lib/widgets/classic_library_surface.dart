import 'package:flutter/material.dart';
import '../models/app_site.dart';
import '../theme/app_themes.dart';
import '../theme/interface_style.dart';
import 'site_background.dart';

/// Restores the original per-library palette and background within the archive
/// navigation. Does not write a global preference or recreate any stored data.
class ClassicLibrarySurface extends StatelessWidget {
  final Widget child;
  const ClassicLibrarySurface({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ValueListenableBuilder<AppSite>(
      valueListenable: SiteController.current,
      builder: (context, site, _) => Theme(
        data: withInterfaceStyle(
            dark ? darkThemeFor(site) : lightThemeFor(site),
            InterfaceStyle.classic),
        child: SiteBackground(child: child),
      ),
    );
  }
}
