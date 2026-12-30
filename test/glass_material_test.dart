import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/models/article.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/theme/interface_style.dart';
import 'package:arcto_reader_app/widgets/article_tile.dart';
import 'package:arcto_reader_app/widgets/glass_panel.dart';
import 'package:arcto_reader_app/widgets/liquid_glass_motion.dart';
import 'package:arcto_reader_app/widgets/parchment_background.dart';
import 'package:arcto_reader_app/widgets/site_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('glass retains each patterned library background: dark=$dark',
        (tester) async {
      final previous = SiteController.current.value;
      addTearDown(() => SiteController.current.value = previous);
      for (final entry in {
        AppSite.arcto: ParchmentBackground,
        AppSite.lenin: LeninBackground,
        AppSite.golovin: GolovinBackground,
      }.entries) {
        SiteController.current.value = entry.key;
        final theme = withInterfaceStyle(
          dark ? darkThemeFor(entry.key) : lightThemeFor(entry.key),
          InterfaceStyle.glass,
        );
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: const SiteBackground(child: SizedBox.expand()),
        ));
        await tester.pumpAndSettle();
        expect(find.byType(entry.value), findsOneWidget);
        expect(find.byType(Image), findsWidgets);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'article text has a stable surface without animated glass: dark=$dark',
        (tester) async {
      var tapped = false;
      final theme = withInterfaceStyle(
        dark ? darkThemeFor(AppSite.arcto) : lightThemeFor(AppSite.arcto),
        InterfaceStyle.glass,
      );
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
            body: ArticleTile(
                article: Article(
              id: 1,
              title: 'Статья',
              author: 'Автор',
              source: '',
              year: '2026',
              text: '',
              url: ''),
          onTap: () => tapped = true,
        )),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(GlassPanel), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      final plate = tester
          .widget<Material>(find
              .descendant(
                  of: find.byType(ArticleTile), matching: find.byType(Material))
              .first)
          .color!;
      for (final background in [Colors.black, Colors.white]) {
        final surface = Color.alphaBlend(plate, background);
        final a = theme.colorScheme.onSurface.computeLuminance();
        final b = surface.computeLuminance();
        final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
        expect(ratio, greaterThanOrEqualTo(4.5));
      }
      await tester.tap(find.text('Статья'));
      expect(tapped, isTrue);
    });
  }

  testWidgets('high contrast disables transparency and ambient movement',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: withInterfaceStyle(
          lightThemeFor(AppSite.arcto), InterfaceStyle.glass),
      home: const MediaQuery(
        data: MediaQueryData(highContrast: true),
        child: LiquidGlassMotion(
            enabled: true,
            child: GlassPanel(child: SizedBox(width: 200, height: 100))),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    final gradients = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((w) => w.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.gradient)
        .whereType<LinearGradient>();
    expect(gradients, isNotEmpty);
    expect(gradients.last.colors.every((c) => c.a == 1), isTrue);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
