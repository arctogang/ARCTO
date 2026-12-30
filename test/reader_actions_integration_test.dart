import 'dart:io';

import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/screens/article_screen.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/theme/interface_style.dart';
import 'package:arcto_reader_app/widgets/reader_actions_menu.dart';
import 'package:arcto_reader_app/widgets/reading_progress_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = DatabaseHelper.instance;
  final speechCalls = <MethodCall>[];
  String? clipboard;
  const speech = MethodChannel('arcto/offline_speech');
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final directory = await Directory('build/reader-menu-integration-db')
        .absolute
        .create(recursive: true);
    await databaseFactory.setDatabasesPath(directory.path);
    final sql = await db.database;
    await sql.insert(
        'articles',
        {
          'id': -99101,
          'title': 'Проверка меню читалки',
          'author': 'Автор',
          'text': List.filled(
                  300, 'Текст статьи для проверки меню и позиции чтения.')
              .join('\n'),
          'site': 'user',
          'favorite': 0,
          'reading_progress': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(speech, (call) async {
      if (call.method == 'voices') {
        return {'installed': <String>[], 'selected': null};
      }
      if (call.method == 'saved') return false;
      speechCalls.add(call);
      return null;
    });
    messenger.setMockMethodCallHandler(
        const MethodChannel('arcto/offline_speech_events'), (_) async => null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
  });
  tearDownAll(() async {
    await db.close();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      speech,
      const MethodChannel('arcto/offline_speech_events'),
      SystemChannels.platform
    ]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  testWidgets(
      'real reader actions preserve scroll, progress and stored favorite',
      (tester) async {
    Future<void> settleDatabase() async {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 180)));
      await tester.pumpAndSettle();
    }

    Future<void> open() async {
      await tester.tap(find.byTooltip('Действия в читалке'));
      await tester.pumpAndSettle();
    }

    Future<void> choose(ReaderAction action) async {
      await open();
      final tile = find.byKey(ValueKey('reader-action-${action.name}'));
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      await settleDatabase();
    }

    Future<void> reader() async {
      await tester.pumpWidget(MaterialApp(
          theme: withInterfaceStyle(
              lightThemeFor(AppSite.arcto), InterfaceStyle.classic),
          home: const ArticleScreen(articleId: -99101)));
      await settleDatabase();
    }

    await reader();
    final scroll =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    scroll.jumpTo(scroll.maxScrollExtent / 3);
    await tester.pump(const Duration(seconds: 1));
    await settleDatabase();
    final before = scroll.pixels;
    final progress = tester
        .widget<ReadingProgressBar>(find.byType(ReadingProgressBar))
        .value;
    await open();
    await tester.tap(find.byTooltip('Закрыть меню действий'));
    await tester.pumpAndSettle();
    expect(scroll.pixels, before);
    await choose(ReaderAction.favorite);
    expect(scroll.pixels, before);
    expect((await tester.runAsync(() => db.getById(-99101)))!.favorite, isTrue);
    await open();
    expect(find.text('Убрать из избранного'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть меню действий'));
    await tester.pumpAndSettle();
    await choose(ReaderAction.copy);
    expect(clipboard, contains('Проверка меню читалки'));
    expect(clipboard, contains('Текст статьи для проверки меню'));
    final textBefore = tester
        .widget<SelectableText>(find.byType(SelectableText).first)
        .style!
        .fontSize!;
    await choose(ReaderAction.largerText);
    expect(
        tester
            .widget<SelectableText>(find.byType(SelectableText).first)
            .style!
            .fontSize,
        textBefore + 1);
    await choose(ReaderAction.smallerText);
    expect(
        tester
            .widget<SelectableText>(find.byType(SelectableText).first)
            .style!
            .fontSize,
        textBefore);
    await choose(ReaderAction.listen);
    expect(speechCalls.where((c) => c.method == 'start'), hasLength(1));
    expect(
        (speechCalls.firstWhere((c) => c.method == 'start').arguments
            as Map)['id'],
        -99101);
    await choose(ReaderAction.start);
    expect(scroll.pixels, 0);
    expect(
        tester
            .widget<ReadingProgressBar>(find.byType(ReadingProgressBar))
            .value,
        greaterThanOrEqualTo(progress));
    await tester.pumpWidget(const SizedBox());
    await settleDatabase();
    await tester.runAsync(db.close);
    await reader();
    final restored = await tester.runAsync(() => db.getById(-99101));
    expect(restored!.favorite, isTrue);
    expect(restored.readingProgress, greaterThanOrEqualTo(progress));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await settleDatabase();
    await tester.runAsync(db.close);
  });
}
