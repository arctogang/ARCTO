import 'dart:async';

import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/widgets/favorite_swipe.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final row = find.byKey(const ValueKey('favorite-swipe-7'));

  Future<void> host(WidgetTester tester,
      {required Future<void> Function(bool) save,
      bool favorite = false,
      bool enabled = true,
      ThemeData? theme,
      double scale = 1,
      bool reducedMotion = false,
      VoidCallback? onTap}) async {
    await tester.pumpWidget(MaterialApp(
        theme: theme,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: reducedMotion),
            child: child!),
        home: Scaffold(
            body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                    width: 360,
                    child: FavoriteSwipe(
                        articleId: 7,
                        favorite: favorite,
                        enabled: enabled,
                        onChanged: save,
                        builder: (saved, busy) => ListTile(
                            title: const Text('Статья'),
                            trailing: saved ? const Icon(Icons.bookmark) : null,
                            onTap: busy ? null : onTap)))))));
    await tester.pumpAndSettle();
  }

  Future<void> swipe(WidgetTester tester, {bool left = false}) async {
    await tester.drag(row, Offset(left ? -240 : 240, 0));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'either direction toggles without deleting or opening the article',
      (tester) async {
    final writes = <bool>[];
    var taps = 0;
    await host(tester, save: (v) async => writes.add(v), onTap: () => taps++);
    await swipe(tester);
    expect(writes, [true]);
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
    expect(row, findsOneWidget);
    await swipe(tester, left: true);
    expect(writes, [true, false]);
    expect(find.byIcon(Icons.bookmark), findsNothing);
    expect(taps, 0);
    await tester.tap(find.text('Статья'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('short slow swipe cancels without saving', (tester) async {
    final writes = <bool>[];
    await host(tester, save: (v) async => writes.add(v));
    final before = tester.getRect(row);
    await tester.timedDrag(
        row, const Offset(45, 0), const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    expect(tester.getRect(row), before);
    expect(find.text('Добавлено в избранное'), findsNothing);
  });

  testWidgets('failure keeps prior favorite and allows retry', (tester) async {
    var fail = true;
    final writes = <bool>[];
    await host(tester, favorite: true, save: (v) async {
      if (fail) throw StateError('Database unavailable');
      writes.add(v);
    });
    await swipe(tester, left: true);
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
    expect(
        find.textContaining('Не удалось изменить избранное'), findsOneWidget);
    fail = false;
    await swipe(tester, left: true);
    expect(writes, [false]);
    expect(find.byIcon(Icons.bookmark), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending save blocks duplicates and tap until it finishes',
      (tester) async {
    final pending = Completer<void>();
    var calls = 0;
    var taps = 0;
    await host(tester,
        save: (_) {
          calls++;
          return pending.future;
        },
        onTap: () => taps++);
    await tester.drag(row, const Offset(240, 0));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(tester.widget<GestureDetector>(row).onHorizontalDragStart, isNull);
    await tester.dragFrom(tester.getCenter(row), const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(taps, 0);
    pending.complete();
    await tester.pumpAndSettle();
    expect(
        tester.widget<GestureDetector>(row).onHorizontalDragStart, isNotNull);
  });

  testWidgets('save can complete after a filtered row is removed',
      (tester) async {
    final pending = Completer<void>();
    await host(tester, save: (_) => pending.future);
    await tester.drag(row, const Offset(240, 0));
    await tester.pumpAndSettle();
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: Text('Пусто'))));
    pending.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    var calls = 0;
    await host(tester, save: (_) async {
      calls++;
    });
    await swipe(tester);
    expect(calls, 1);
  });

  testWidgets('parent changes update favorite and disabled rows cannot swipe',
      (tester) async {
    final writes = <bool>[];
    await host(tester, save: (v) async => writes.add(v));
    await host(tester,
        favorite: true, enabled: false, save: (v) async => writes.add(v));
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
    await swipe(tester);
    expect(writes, isEmpty);
  });

  testWidgets('vertical scrolling keeps the gesture separate from favorites',
      (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(
      children: [
        for (var i = 0; i < 25; i++)
          FavoriteSwipe(
            articleId: i,
            favorite: false,
            onChanged: (_) async {
              calls++;
            },
            builder: (_, __) => ListTile(title: Text('Статья $i')),
          )
      ],
    ))));
    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(position.pixels, greaterThan(100));
    expect(calls, 0);
  });

  testWidgets('Ctrl+B toggles a focused row without changing the design',
      (tester) async {
    final writes = <bool>[];
    await host(tester, save: (v) async => writes.add(v), onTap: () {});
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(writes, [true]);
  });

  testWidgets('themes, large text and reduced motion support both directions',
      (tester) async {
    for (final theme in [
      lightThemeFor(AppSite.arcto),
      darkThemeFor(AppSite.arcto)
    ]) {
      final writes = <bool>[];
      await host(tester,
          save: (v) async => writes.add(v),
          theme: theme,
          scale: 2,
          reducedMotion: true);
      await swipe(tester);
      await swipe(tester, left: true);
      expect(
          tester
              .widget<Transform>(
                  find.byKey(const ValueKey('favorite-motion-7')))
              .transform
              .getTranslation()
              .x,
          0);
      expect(writes, [true, false]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
