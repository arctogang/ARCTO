import 'package:arcto_reader_app/theme/interface_style.dart';
import 'package:arcto_reader_app/widgets/collapsing_library_panel.dart';
import 'package:arcto_reader_app/widgets/glass_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final dark in [false, true]) {
    for (final hasCategories in [false, true]) {
      testWidgets(
          'collapses the bubble and exposes the last row: '
          'dark=$dark categories=$hasCategories', (tester) async {
        tester.view.physicalSize = const Size(390, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = ScrollController();
        addTearDown(controller.dispose);
        var taps = 0;
        await tester.pumpWidget(MaterialApp(
          theme: withInterfaceStyle(
            ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
            InterfaceStyle.glass,
          ),
          home: Scaffold(
            body: CustomScrollView(
              controller: controller,
              slivers: [
                const SliverToBoxAdapter(child: SizedBox(height: 180)),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: CollapsingLibraryPanel(
                    search: const TextField(
                        decoration: InputDecoration(hintText: 'Поиск')),
                    categories: hasCategories
                        ? TextButton(
                            onPressed: () => taps++,
                            child: const Text('Раздел'))
                        : null,
                    categoryHeight: 52,
                  ),
                ),
                SliverList.builder(
                  itemCount: 30,
                  itemBuilder: (_, i) => SizedBox(
                      key: ValueKey('row-$i'),
                      height: 48,
                      child: Text('Статья $i')),
                ),
              ],
            ),
          ),
        ));
        await tester.pumpAndSettle();
        final expanded = tester.getSize(find.byType(GlassPanel)).height;
        expect(find.byType(TextField).hitTestable(), findsOneWidget);
        if (hasCategories) await tester.tap(find.text('Раздел'));

        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pumpAndSettle();
        final collapsed = hasCategories
            ? tester.getSize(find.byType(GlassPanel)).height
            : 0.0;
        expect(collapsed, lessThan(expanded - 50));
        expect(collapsed, hasCategories ? 52 : 0);
        expect(find.byType(TextField).hitTestable(), findsNothing);
        expect(tester.getBottomLeft(find.byKey(const ValueKey('row-29'))).dy,
            lessThanOrEqualTo(700));
        if (hasCategories) {
          expect(find.text('Раздел').hitTestable(), findsOneWidget);
          await tester.tap(find.text('Раздел'));
          expect(taps, 2);
        }
        expect(tester.takeException(), isNull);

        controller.jumpTo(0);
        await tester.pumpAndSettle();
        expect(find.byType(TextField).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
