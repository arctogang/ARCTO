import 'dart:async';

import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/widgets/reader_actions_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const items = [
    ReaderActionItem(ReaderAction.smallerText, Icons.text_decrease, 'Меньше'),
    ReaderActionItem(ReaderAction.largerText, Icons.text_increase, 'Больше'),
    ReaderActionItem(
        ReaderAction.favorite, Icons.bookmark_border, 'В избранное'),
    ReaderActionItem(ReaderAction.copy, Icons.copy_all, 'Копировать текст'),
    ReaderActionItem(ReaderAction.listen, Icons.headphones, 'Слушать'),
    ReaderActionItem(ReaderAction.start, Icons.vertical_align_top, 'К началу'),
  ];
  Finder action(ReaderAction a) =>
      find.byKey(ValueKey('reader-action-${a.name}'));
  final panel = find.byKey(const ValueKey('reader-actions-panel'));

  Future<void> host(WidgetTester tester,
      {List<ReaderActionItem> Function()? buildItems,
      required Future<void> Function(ReaderAction) onSelected,
      Listenable? updates,
      ThemeData? theme,
      double scale = 1,
      bool reducedMotion = false}) async {
    await tester.pumpWidget(MaterialApp(
        theme: theme,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: reducedMotion),
            child: child!),
        home: Scaffold(
            body: const Center(child: Text('Текст статьи')),
            appBar: AppBar(actions: [
              ReaderActionsMenuButton(
                  items: buildItems ?? () => items,
                  updates: updates,
                  onSelected: onSelected)
            ]))));
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Действия в читалке'));
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
  }

  testWidgets('each action runs once after the closing route is removed',
      (tester) async {
    final selected = <ReaderAction>[];
    await host(tester, onSelected: (value) async {
      expect(panel, findsNothing);
      selected.add(value);
    });
    for (final item in items) {
      await open(tester);
      await tester.ensureVisible(action(item.action));
      await tester.tap(action(item.action));
      await tester.pumpAndSettle();
      expect(selected.last, item.action);
    }
    expect(selected, ReaderAction.values);
    expect(tester.takeException(), isNull);
  });

  testWidgets('close, outside, system back and Escape cancel without actions',
      (tester) async {
    final selected = <ReaderAction>[];
    await host(tester, onSelected: (v) async => selected.add(v));
    await open(tester);
    await tester.tap(find.byTooltip('Закрыть меню действий'));
    await tester.pumpAndSettle();
    await open(tester);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(selected, isEmpty);
    final opener = tester.widget<IconButton>(find.byType(IconButton).first);
    expect(opener.focusNode!.hasFocus, isTrue);
  });

  testWidgets('double selection while closing cannot pop the reader',
      (tester) async {
    final selected = <ReaderAction>[];
    await host(tester, onSelected: (v) async => selected.add(v));
    await open(tester);
    final point = tester.getCenter(action(ReaderAction.copy));
    await tester.tapAt(point);
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(selected, [ReaderAction.copy]);
    expect(find.text('Текст статьи'), findsOneWidget);
    await open(tester);
  });

  testWidgets('live status updates and disabled actions remain accurate',
      (tester) async {
    final updates = ValueNotifier(false);
    addTearDown(updates.dispose);
    final selected = <ReaderAction>[];
    await host(tester,
        updates: updates,
        onSelected: (v) async => selected.add(v),
        buildItems: () => [
              const ReaderActionItem(ReaderAction.smallerText,
                  Icons.text_decrease, 'Минимальный размер',
                  enabled: false),
              ReaderActionItem(ReaderAction.listen, Icons.headphones,
                  updates.value ? 'Пауза озвучки' : 'Слушать'),
            ]);
    await open(tester);
    await tester.tap(action(ReaderAction.smallerText));
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(selected, isEmpty);
    updates.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Пауза озвучки'), findsOneWidget);
    expect(find.text('Слушать'), findsNothing);
  });

  testWidgets('keyboard reaches an action and activates it', (tester) async {
    final selected = <ReaderAction>[];
    await host(tester, onSelected: (v) async => selected.add(v));
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selected, [ReaderAction.smallerText]);
    expect(panel, findsNothing);
  });

  testWidgets('pending or failed action does not allow duplicate submission',
      (tester) async {
    final pending = Completer<void>();
    var calls = 0;
    await host(tester, onSelected: (_) {
      calls++;
      return pending.future;
    });
    await open(tester);
    await tester.tap(action(ReaderAction.copy));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Действия в читалке'));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(calls, 1);
    pending.completeError(StateError('Clipboard unavailable'));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Не удалось выполнить действие'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await open(tester);
  });

  testWidgets('classic themes, 200% text, landscape and live resizing fit',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final theme in [
      lightThemeFor(AppSite.arcto),
      darkThemeFor(AppSite.arcto)
    ]) {
      await host(tester, theme: theme, scale: 2, onSelected: (_) async {});
      await open(tester);
      expect(tester.widget<Material>(panel).color, theme.colorScheme.surface);
      tester.view.physicalSize = const Size(640, 360);
      await tester.pumpAndSettle();
      await tester.ensureVisible(action(ReaderAction.start));
      await tester.pumpAndSettle();
      expect(tester.getRect(action(ReaderAction.start)).bottom, lessThan(360));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Закрыть меню действий'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      tester.view.physicalSize = const Size(360, 640);
    }
  });

  testWidgets('reduced motion opens and closes without transition',
      (tester) async {
    await host(tester, reducedMotion: true, onSelected: (_) async {});
    await tester.tap(find.byTooltip('Действия в читалке'));
    await tester.pump();
    final route = ModalRoute.of(tester.element(panel))!;
    expect(route.transitionDuration, Duration.zero);
    expect(route.reverseTransitionDuration, Duration.zero);
    await tester.tap(action(ReaderAction.copy));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
  });
}
