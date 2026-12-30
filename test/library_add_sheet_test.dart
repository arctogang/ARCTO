import 'package:arcto_reader_app/widgets/library_add_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final action in LibraryAddAction.values) {
    testWidgets('sheet returns ${action.name} after choosing a visible option',
        (tester) async {
      LibraryAddAction? selected;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (context) => FilledButton(
                      onPressed: () async {
                        selected = await showLibraryAddSheet(context);
                      },
                      child: const Text('Open'))))));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final row = find.byKey(ValueKey('add-${action.name}'));
      await tester.scrollUntilVisible(row, 100,
          scrollable: find
              .descendant(
                  of: find.byType(LibraryAddSheet),
                  matching: find.byType(Scrollable))
              .first);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      if (row.hitTestable().evaluate().isEmpty) {
        await tester.drag(find.byType(LibraryAddSheet), const Offset(0, -300));
        await tester.pumpAndSettle();
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
      }
      expect(row.hitTestable(), findsOneWidget);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(selected, action);
      expect(find.byType(LibraryAddSheet), findsNothing);
    });
  }
  testWidgets('close and swipe dismiss without selecting an import',
      (tester) async {
    LibraryAddAction? selected;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => FilledButton(
                    onPressed: () async {
                      selected = await showLibraryAddSheet(context);
                    },
                    child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    expect(find.byType(LibraryAddSheet), findsNothing);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.dragFrom(
        tester.getTopLeft(find.byType(BottomSheet)) + const Offset(150, 14),
        const Offset(0, 700));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    expect(find.byType(LibraryAddSheet), findsNothing);
  });
  for (final brightness in Brightness.values) {
    testWidgets('large text and reduced motion in $brightness', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(2),
                  disableAnimations: true),
              child: child!),
          home: Scaffold(
              body: Builder(
                  builder: (context) => FilledButton(
                      onPressed: () => showLibraryAddSheet(context),
                      child: const Text('Open'))))));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('add-zip'));
      await tester.scrollUntilVisible(row, 100,
          scrollable: find
              .descendant(
                  of: find.byType(LibraryAddSheet),
                  matching: find.byType(Scrollable))
              .first);
      await tester.scrollUntilVisible(row, 100,
          scrollable: find
              .descendant(
                  of: find.byType(LibraryAddSheet),
                  matching: find.byType(Scrollable))
              .first);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      expect(row.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
