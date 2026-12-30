import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/theme/interface_style.dart';
import 'package:arcto_reader_app/widgets/liquid_category_strip.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
        'category lens moves across variable widths and retains multiple filters $dark',
        (tester) async {
      final selected = <String>{'Ацефал'};
      await tester.pumpWidget(MaterialApp(
          theme: withInterfaceStyle(
              dark ? darkThemeFor(AppSite.arcto) : lightThemeFor(AppSite.arcto),
              InterfaceStyle.glass),
          home: StatefulBuilder(
              builder: (context, update) => Scaffold(
                      body: LiquidCategoryStrip(items: [
                    for (final label in [
                      'Ацефал',
                      'Русская Вещь',
                      'Милый Ангел'
                    ])
                      LiquidCategoryItem(
                          id: label,
                          label: label,
                          selected: selected.contains(label),
                          onTap: () => update(() {
                                if (!selected.add(label)) {
                                  selected.remove(label);
                                }
                              })),
                  ])))));
      await tester.pumpAndSettle();
      final lens = find.byKey(const ValueKey('liquid-category-lens'));
      final initial = tester.getCenter(lens).dx;
      await tester.tap(find.text('Русская Вещь'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final middle = tester.getCenter(lens).dx;
      await tester.pumpAndSettle();
      final finalPosition = tester.getCenter(lens).dx;
      expect(middle, greaterThan(initial));
      expect(middle, lessThan(finalPosition));
      expect(selected, {'Ацефал', 'Русская Вещь'});
      await tester.tap(find.text('Русская Вещь'));
      await tester.pumpAndSettle();
      expect(selected, {'Ацефал'});
      expect(tester.getCenter(lens).dx, closeTo(initial, 1));
      await tester.tap(find.text('Ацефал'));
      await tester.pumpAndSettle();
      final opacity = tester.widget<AnimatedOpacity>(find
          .ancestor(of: lens, matching: find.byType(AnimatedOpacity))
          .first);
      expect(opacity.opacity, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('horizontal scroll does not change selected categories',
      (tester) async {
    var changes = 0;
    await tester.pumpWidget(MaterialApp(
        theme: withInterfaceStyle(
            lightThemeFor(AppSite.arcto), InterfaceStyle.glass),
        home: Scaffold(
            body: LiquidCategoryStrip(items: [
          for (var i = 0; i < 15; i++)
            LiquidCategoryItem(
                id: '$i',
                label: 'Категория $i',
                selected: i == 0,
                onTap: () => changes++),
        ]))));
    await tester.pumpAndSettle();
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(-450, 0));
    await tester.pumpAndSettle();
    expect(changes, 0);
    expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}
