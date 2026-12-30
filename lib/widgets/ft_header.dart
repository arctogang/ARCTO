import 'package:flutter/material.dart';

/// The print cover stays intact. The ASCII ridge echoes its rock silhouette.
class FtHeader extends StatelessWidget {
  const FtHeader({super.key, required this.onOpenContents});
  final VoidCallback onOpenContents;

  static const _ridge = r'''                  .    /\       .
      .       /\     /##\   /\        .
  /\      /\/##\\  /###:\ /##\    /\
_/::\_/\_/+#%##::\/##%#::V##::\__/::\___''';

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final gold = dark ? const Color(0xfff9c45b) : const Color(0xff824607);
    final ink = dark ? const Color(0xfffbf1db) : const Color(0xff292219);
    final mono = TextStyle(
        fontFamily: 'IBM Plex Mono',
        fontSize: 12,
        color: gold,
        fontWeight: FontWeight.w600,
        letterSpacing: .7);
    Widget line(String text, TextStyle style) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, style: style));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Material(
        color: dark ? const Color(0xff10100e) : const Color(0xfff3ead4),
        shape: RoundedRectangleBorder(
            side: BorderSide(color: gold.withValues(alpha: .65)),
            borderRadius: BorderRadius.circular(3)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpenContents,
          child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Image.asset('assets/images/ft/cover.jpg',
                    width: 94,
                    height: 144,
                    alignment: Alignment.topCenter,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true),
                const SizedBox(width: 16),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                      line('[ А. Г. ДУГИН / 2002 ]', mono),
                      const SizedBox(height: 6),
                      line(
                          'Философия\nтрадиционализма',
                          TextStyle(
                              fontFamily: 'Literata',
                              color: ink,
                              fontWeight: FontWeight.w700,
                              fontSize: 21,
                              height: 1.2)),
                      const SizedBox(height: 6),
                      ExcludeSemantics(
                          child: FittedBox(
                              fit: BoxFit.fitWidth,
                              child: Text(_ridge,
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                      fontFamily: 'IBM Plex Mono',
                                      height: 1,
                                      color: gold,
                                      fontSize: 9)))),
                      const SizedBox(height: 9),
                      line('> ОГЛАВЛЕНИЕ _', mono.copyWith(fontSize: 13)),
                    ])),
              ])),
        ),
      ),
    );
  }
}

class FtProgress extends StatelessWidget {
  final double value;
  const FtProgress({super.key, required this.value});
  @override
  Widget build(BuildContext context) {
    final filled = (value * 16).round().clamp(0, 16);
    final percent = (value * 100).round();
    final colors = Theme.of(context).colorScheme;
    return Semantics(
        label: 'Прочитано $percent%',
        excludeSemantics: true,
        child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: '[${'#' * filled}'),
                  TextSpan(
                      text: '-' * (16 - filled),
                      style: TextStyle(color: colors.outline)),
                  TextSpan(text: '] $percent%'),
                ]),
                style: TextStyle(
                    fontFamily: 'IBM Plex Mono',
                    fontSize: 12,
                    height: 1.1,
                    color: colors.primary))));
  }
}
