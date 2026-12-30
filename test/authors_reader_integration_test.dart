import 'dart:io';

import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/screens/authors_screen.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/widgets/article_heading.dart';
import 'package:arcto_reader_app/widgets/author_list_tile.dart';
import 'package:arcto_reader_app/widgets/reading_progress_bar.dart';
import 'package:arcto_reader_app/widgets/speech_playback.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final helper = DatabaseHelper.instance;
  const original = 'Исходный текст статьи без изменений.\nВторой абзац.';
  String? clipboard;
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final directory =
        await Directory.systemTemp.createTemp('arcto_authors_ui_');
    await databaseFactory.setDatabasesPath(directory.path);
    SiteController.current.value = AppSite.arcto;
    await helper.prepareSite(AppSite.arcto);
    final db = await helper.database;
    await db.insert('articles', {
      'id': 900501,
      'title': 'Заголовок для проверки оформления',
      'author': 'Сергей Ёжов',
      'source': 'Раздел журнала',
      'year': '2002',
      'text': original,
      'site': 'arcto',
      'reading_progress': .65
    });
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SpeechPlayback.channel, (call) async {
      if (call.method == 'voices') {
        return {'installed': <String>[], 'selected': null};
      }
      if (call.method == 'saved') return false;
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
  tearDownAll(helper.close);

  testWidgets(
      'authors search opens the exact author and a readable intact article',
      (tester) async {
    Future<void> settle() async {
      for (var i = 0; i < 2; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pumpAndSettle();
      }
    }

    final theme = lightThemeFor(AppSite.arcto);
    await tester
        .pumpWidget(MaterialApp(theme: theme, home: const AuthorsScreen()));
    await settle();
    expect(find.text('Авторы'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'еж');
    await tester.pumpAndSettle();
    final tile = tester.widget<AuthorListTile>(find.byType(AuthorListTile));
    expect(tile.author, 'Сергей Ёжов');
    expect(tile.progress, .65);
    await tester.enterText(find.byType(TextField), 'несуществующее имя');
    await tester.pumpAndSettle();
    expect(find.text('Авторы не найдены'), findsOneWidget);
    await tester.tap(find.byTooltip('Очистить поиск авторов'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text, '');
    await tester.enterText(find.byType(TextField), 'ЁЖ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сергей Ёжов'));
    await tester.pump();
    await settle();
    expect(find.text('Статьи: 1'), findsOneWidget);
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        theme.colorScheme.surface);
    expect(
        tester
            .widget<ReadingProgressBar>(find.byWidgetPredicate((w) =>
                w is ReadingProgressBar && w.label == 'Прочитано у автора'))
            .value,
        .65);
    await tester.tap(find.text('Заголовок для проверки оформления'));
    await tester.pump();
    await settle();
    expect(find.byType(ArticleHeading), findsOneWidget);
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        theme.colorScheme.surface);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(
        find.descendant(
            of: find.byType(AppBar),
            matching: find.byTooltip('Действия в читалке')),
        findsOneWidget);
    expect(
        find.byKey(const ValueKey('article-heading-author')), findsOneWidget);
    final listen =
        tester.widget<TextButton>(find.widgetWithText(TextButton, 'Слушать'));
    expect(listen.style!.foregroundColor!.resolve({}),
        theme.appBarTheme.foregroundColor);
    expect(
        tester
            .widget<ReadingProgressBar>(find.byType(ReadingProgressBar))
            .foregroundColor,
        theme.appBarTheme.foregroundColor);
    await tester.tap(find.byTooltip('Копировать текст'));
    await tester.pumpAndSettle();
    expect(clipboard, contains(original));
    final before = await tester.runAsync(() => helper.getById(900501));
    expect(before!.text, original);
    expect(before.readingProgress, .65);
    SpeechPlayback.status.value = {
      'id': 900501,
      'state': 'paused',
      'recording': true,
      'duration': 0
    };
    await tester.pumpAndSettle();
    final loadingHeight = tester.getSize(find.byType(AppBar)).height;
    SpeechPlayback.status.value = {
      'id': 900501,
      'state': 'paused',
      'recording': true,
      'duration': 120000,
      'speed': 1.0
    };
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AppBar)).height,
        greaterThan(loadingHeight + 40));
    SpeechPlayback.status.value = {
      'id': 900501,
      'state': 'playing',
      'recording': true,
      'duration': 120000,
      'position': 15000,
      'speed': 1.0
    };
    await tester.pumpAndSettle();
    final timeline = tester.widget<SpeechTimeline>(find.byType(SpeechTimeline));
    expect(timeline.foregroundColor, theme.appBarTheme.foregroundColor);
    expect(tester.widget<Slider>(find.byType(Slider)).activeColor,
        theme.appBarTheme.foregroundColor);
    expect(tester.takeException(), isNull);
    SpeechPlayback.status.value = {'state': 'idle'};
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await settle();
    await tester.runAsync(helper.close);
    final reopened = await tester.runAsync(() => helper.getById(900501));
    expect(reopened!.text, original);
    expect(reopened.readingProgress, greaterThanOrEqualTo(.65));
    await tester.runAsync(helper.close);
  });

  testWidgets(
      'authors search stays usable in landscape with keyboard and large text',
      (tester) async {
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() => helper.prepareSite(AppSite.arcto));
    await tester.pumpWidget(MaterialApp(
        theme: darkThemeFor(AppSite.arcto),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2),
                viewInsets: const EdgeInsets.only(bottom: 180)),
            child: child!),
        home: const AuthorsScreen()));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'еж');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Сергей Ёжов'), 100,
        scrollable: find
            .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable))
            .first);
    expect(find.text('Сергей Ёжов'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.runAsync(helper.close);
  });
}
