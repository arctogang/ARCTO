import 'package:arcto_reader_app/theme/arcto_motion.dart';
import 'package:arcto_reader_app/widgets/favorite_swipe.dart';
import 'package:arcto_reader_app/widgets/library_add_sheet.dart';
import 'package:arcto_reader_app/widgets/playback_speed_sheet.dart';
import 'package:arcto_reader_app/widgets/reader_actions_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final row = find.byKey(const ValueKey('favorite-swipe-41'));
  double x(WidgetTester tester) => tester
      .widget<Transform>(find.byKey(const ValueKey('favorite-motion-41')))
      .transform
      .getTranslation()
      .x;

  Future<void> swipeHost(WidgetTester tester, List<bool> writes,
      {bool reduced = false}) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: child!),
      home: Scaffold(
          body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
            width: 360,
            child: FavoriteSwipe(
              articleId: 41,
              favorite: false,
              onChanged: (v) async => writes.add(v),
              builder: (_, busy) => ListTile(
                  title: const Text('Статья'), onTap: busy ? null : () {}),
            )),
      )),
    ));
    await tester.pumpAndSettle();
  }

  Future<TestGesture> drag(WidgetTester tester, double delta) async {
    final gesture = await tester.startGesture(tester.getCenter(row));
    await gesture.moveBy(const Offset(24, 0));
    await tester.pump();
    await gesture.moveBy(Offset(delta, 0));
    await tester.pump();
    return gesture;
  }

  test('settling curve has stable endpoints and no overshoot', () {
    var previous = 0.0;
    expect(ArctoMotion.settleCurve.transform(0), 0);
    expect(ArctoMotion.settleCurve.transform(1), 1);
    for (var i = 0; i <= 100; i++) {
      final next = ArctoMotion.settleCurve.transform(i / 100);
      expect(next, inInclusiveRange(previous, 1));
      previous = next;
    }
  });

  testWidgets('swipe tracks finger and settles continuously after cancellation',
      (tester) async {
    final writes = <bool>[];
    await swipeHost(tester, writes);
    final gesture = await drag(tester, 80);
    final before = x(tester);
    expect(before, closeTo(80, 1));
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump();
    expect(x(tester), closeTo(before - 20, 1));
    await gesture.cancel();
    await tester.pump();
    expect(x(tester), closeTo(before - 20, 1));
    await tester.pump(const Duration(milliseconds: 80));
    expect(x(tester), inExclusiveRange(0, before - 20));
    await tester.pumpAndSettle();
    expect(x(tester), 0);
    expect(writes, isEmpty);
  });

  testWidgets('pointer cancellation past commit threshold never saves',
      (tester) async {
    final writes = <bool>[];
    await swipeHost(tester, writes);
    final gesture = await drag(tester, 210);
    expect(x(tester), greaterThan(126));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(x(tester), 0);
    expect(writes, isEmpty);
  });

  testWidgets('short fast flick commits once then settles exactly at rest',
      (tester) async {
    final writes = <bool>[];
    await swipeHost(tester, writes);
    await tester.fling(row, const Offset(-90, 0), 1400);
    await tester.pumpAndSettle();
    expect(writes, [true]);
    expect(x(tester), 0);
  });

  testWidgets(
      'a new touch interrupts a returning swipe without a position jump',
      (tester) async {
    final writes = <bool>[];
    await swipeHost(tester, writes);
    final first = await drag(tester, 100);
    await first.cancel();
    await tester.pump(const Duration(milliseconds: 70));
    final before = x(tester);
    expect(before, greaterThan(0));
    final second = await tester.startGesture(tester.getCenter(row));
    await tester.pump();
    expect(x(tester), closeTo(before, .01));
    await tester.pump(const Duration(milliseconds: 70));
    expect(x(tester), closeTo(before, .01));
    await second.moveBy(const Offset(-24, 0));
    await tester.pump();
    await second.moveBy(const Offset(-20, 0));
    await tester.pump();
    expect(x(tester), lessThan(before));
    await second.cancel();
    await tester.pumpAndSettle();
    expect(x(tester), 0);
    expect(writes, isEmpty);
  });

  testWidgets(
      'changing direction before release restores instead of committing',
      (tester) async {
    final writes = <bool>[];
    await swipeHost(tester, writes);
    final gesture = await drag(tester, 180);
    await gesture.moveBy(const Offset(-140, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    expect(x(tester), 0);
  });

  testWidgets('backgrounding during drag clears position without saving',
      (tester) async {
    final writes = <bool>[];
    await swipeHost(tester, writes);
    final gesture = await drag(tester, 210);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(x(tester), 0);
    await gesture.cancel();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
  });

  testWidgets('reduced motion cancels a drag immediately', (tester) async {
    final writes = <bool>[];
    await swipeHost(tester, writes, reduced: true);
    final gesture = await drag(tester, 100);
    await gesture.cancel();
    await tester.pump();
    expect(x(tester), 0);
    expect(writes, isEmpty);
  });

  testWidgets(
      'reader menu can close mid-opening and reopen without stray actions',
      (tester) async {
    final actions = <ReaderAction>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
      appBar: AppBar(actions: [
        ReaderActionsMenuButton(
          items: () => const [
            ReaderActionItem(ReaderAction.copy, Icons.copy_all, 'Копировать')
          ],
          onSelected: (a) async => actions.add(a),
        )
      ]),
    )));
    await tester.tap(find.byTooltip('Действия в читалке'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    await tester.tap(find.byTooltip('Закрыть меню действий'));
    await tester.pumpAndSettle();
    expect(actions, isEmpty);
    expect(find.byKey(const ValueKey('reader-actions-panel')), findsNothing);
    await tester.tap(find.byTooltip('Действия в читалке'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Копировать'));
    await tester.pumpAndSettle();
    expect(actions, [ReaderAction.copy]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet reverses mid-opening and rejects repeated selection',
      (tester) async {
    LibraryAddAction? selected;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
      builder: (context) => TextButton(
          onPressed: () async {
            selected = await showLibraryAddSheet(context);
          },
          child: const Text('Импорт')),
    ))));
    await tester.tap(find.text('Импорт'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    final sheet = find.byType(BottomSheet);
    final before = tester.getTopLeft(sheet).dy;
    Navigator.of(tester.element(find.byType(LibraryAddSheet))).pop();
    await tester.pump();
    expect(tester.getTopLeft(sheet).dy, closeTo(before, 1));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    await tester.tap(find.text('Импорт'));
    await tester.pumpAndSettle();
    final point = tester.getCenter(find.byKey(const ValueKey('add-epub')));
    await tester.tapAt(point);
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(selected, LibraryAddAction.epub);
    expect(find.text('Импорт'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'speed ruler can retarget before its previous animation completes',
      (tester) async {
    final values = <double>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: PlaybackSpeedSheet(
                initialValue: 1, onChanged: (v) async => values.add(v)))));
    await tester.tap(find.byKey(const ValueKey('speed-1.5')));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byKey(const ValueKey('speed-0.75')));
    await tester.pumpAndSettle();
    expect(values, [1.5, .75]);
    expect(tester.widget<Slider>(find.byType(Slider)).value, .75);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet tracks drag reversal and returns without applying a value',
      (tester) async {
    final values = <double>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
      builder: (context) => TextButton(
          onPressed: () => showPlaybackSpeedSheet(context,
              initialValue: 1, onChanged: (v) async => values.add(v)),
          child: const Text('Скорость')),
    ))));
    await tester.tap(find.text('Скорость'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    final top = tester.getTopLeft(sheet).dy;
    final gesture = await tester
        .startGesture(tester.getTopLeft(sheet) + const Offset(150, 12));
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 100));
    await tester.pump();
    final down = tester.getTopLeft(sheet).dy;
    expect(down, greaterThan(top + 50));
    await gesture.moveBy(const Offset(0, -80));
    await tester.pump();
    expect(tester.getTopLeft(sheet).dy, lessThan(down));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    expect(tester.getTopLeft(sheet).dy, closeTo(top, 1));
    expect(values, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
