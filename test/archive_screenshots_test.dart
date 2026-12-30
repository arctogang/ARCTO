import 'package:arcto_reader_app/screens/splash_screen.dart';
import 'package:arcto_reader_app/widgets/about_dialog.dart';
import 'package:arcto_reader_app/widgets/site_loader.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/screens/library_screen.dart';
import 'package:arcto_reader_app/screens/article_screen.dart';
import 'package:arcto_reader_app/screens/authors_screen.dart';
import 'package:arcto_reader_app/screens/sites_screen.dart';
import 'package:arcto_reader_app/screens/user_libraries_screen.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/theme/interface_style.dart';
import 'package:arcto_reader_app/widgets/arcto_header.dart';
import 'package:arcto_reader_app/widgets/site_background.dart';
import 'package:arcto_reader_app/widgets/library_add_sheet.dart';
import 'package:arcto_reader_app/widgets/playback_speed_sheet.dart';
import 'package:arcto_reader_app/widgets/article_tile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out =
      Platform.environment['ARCTO_CAPTURE_DIR'] ?? 'build/classic-captures';
  final boundaryKey = GlobalKey();
  setUpAll(() async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'arcto/offline_speech_events',
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events'
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(channel), (_) async => null);
    }
    messenger.setMockMethodCallHandler(
        const MethodChannel('xyz.luan/audioplayers'), (call) async {
      if (call.method == 'create') {
        final id = (call.arguments as Map)['playerId'];
        messenger.setMockMethodCallHandler(
            MethodChannel('xyz.luan/audioplayers/events/$id'),
            (_) async => null);
      }
      return null;
    });
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await Directory('$out/capture-db').create(recursive: true);
    await databaseFactory.setDatabasesPath('$out/capture-db');
    final icon = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icon.load();
    final literata = FontLoader('Literata')
      ..addFont(rootBundle.load('assets/fonts/Literata.ttf'));
    await literata.load();
    final mono = FontLoader('IBM Plex Mono')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexMono.ttf'));
    await mono.load();
    for (final pair in [
      ('Georgia', 'C:/Windows/Fonts/georgia.ttf'),
      (
        'Roboto',
        '${Platform.environment['FLUTTER_ROOT'] ?? 'flutter'}/bin/cache/artifacts/material_fonts/roboto-regular.ttf'
      ),
    ]) {
      final file = File(pair.$2);
      if (await file.exists()) {
        final font = FontLoader(pair.$1)
          ..addFont(file.readAsBytes().then((b) => ByteData.sublistView(b)));
        await font.load();
      }
    }
  });
  testWidgets('classic 1.4.8 library layout and local import sheet',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SiteController.current.value = AppSite.arcto;
    await tester
        .runAsync(() => DatabaseHelper.instance.prepareSite(AppSite.arcto));
    Future<void> render(Widget page, Brightness brightness,
        {InterfaceStyle style = InterfaceStyle.classic}) async {
      await tester.pumpWidget(RepaintBoundary(
          key: boundaryKey,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: withInterfaceStyle(
                  brightness == Brightness.dark
                      ? darkThemeFor(SiteController.current.value)
                      : lightThemeFor(SiteController.current.value),
                  style),
              home: SiteBackground(child: page))));
      // Real SQLite futures can enqueue another refresh when a reader
      // is disposed. Allow those futures to finish before settling animations.
      for (var i = 0; i < 80; i++) {
        await tester.runAsync(() =>
            Future<void>.delayed(Duration(milliseconds: i == 0 ? 400 : 100)));
        await tester.pump(const Duration(milliseconds: 16));
        if (i > 0 && find.byType(SiteLoader).evaluate().isEmpty) break;
      }
      expect(find.byType(SiteLoader), findsNothing);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    Future<void> capture(String name) async {
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$out/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    // The title should be the only text on the animated splash screen.
    await render(const SplashScreen(), Brightness.light);
    final titles = find.descendant(
        of: find.byType(SplashScreen), matching: find.byType(Text));
    expect(titles, findsOneWidget);
    expect(tester.widget<Text>(titles).data, AppSite.arcto.title);
    await capture('splash-light');
    await tester.pumpWidget(const SizedBox());
    // Complete the minimum display timer after disposal.
    await tester.pump(const Duration(seconds: 3));
    await render(const ArctoAboutDialog(), Brightness.light);
    expect(find.text('Арктогея · Arcto'), findsOneWidget);
    await capture('about-light');

    for (final brightness in Brightness.values) {
      final suffix = brightness.name;
      await render(const LibraryScreen(), brightness);
      expect(find.byType(ArctoHeader), findsOneWidget);
      expect(find.text('Манифест АРКТОГЕИ'), findsOneWidget);
      await capture('classic-articles-$suffix');
      await render(SitesScreen(onSiteSelected: (_) {}), brightness);
      expect(find.text('Арктогея Олд'), findsNothing);
      await capture('classic-libraries-$suffix');
      await render(const UserLibrariesScreen(), brightness);
      await tester.tap(find.text('Загрузить EPUB, FB2 или ZIP'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryAddSheet), findsOneWidget);
      await capture('add-sheet-$suffix');
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      final articleId = await tester.runAsync(() async {
        final sql = await DatabaseHelper.instance.database;
        final rows = await sql.query('articles',
            columns: ['id'],
            where: 'site = ?',
            whereArgs: ['arcto'],
            orderBy: 'id',
            limit: 1);
        return rows.first['id'] as int;
      });
      final oldDisableShadows = debugDisableShadows;
      debugDisableShadows = false;
      await render(ArticleScreen(articleId: articleId!), brightness);
      final page =
          tester.widget<ColoredBox>(find.byKey(const ValueKey('reader-paper')));
      expect(
          page.color,
          brightness == Brightness.dark
              ? const Color(0xff242423)
              : const Color(0xfff7f4ed));
      await capture('reader-actions-$suffix');
      await tester.tap(find.byTooltip('Действия в читалке'));
      await tester.pumpAndSettle();
      await capture('reader-menu-$suffix');
      await tester.tap(find.byTooltip('Закрыть меню действий'));
      await tester.pumpAndSettle();
      await render(
          ArticleScreen(key: ValueKey('long-heading-$suffix'), articleId: 1044),
          brightness);
      await capture('reader-heading-long-$suffix');
      await render(
          ArticleScreen(key: ValueKey('mention-$suffix'), articleId: 831),
          brightness);
      await capture('mention-$suffix');
      debugDisableShadows = oldDisableShadows;
      await render(const AuthorsScreen(), brightness);
      await capture('authors-$suffix');
      await tester.enterText(find.byType(TextField), 'А.Г. Дугин');
      await tester.pumpAndSettle();
      expect(find.text('Александр Дугин'), findsOneWidget);
      await capture('author-search-$suffix');
      await tester.tap(find.byTooltip('Настройки'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Импорт'));
      await tester.pumpAndSettle();
      expect(find.text('Экспорт'), findsOneWidget);
      await capture('reading-settings-$suffix');
      Navigator.of(tester.element(find.text('Импорт'))).pop();
      await tester.pumpAndSettle();
      await render(
          const AuthorArticlesScreen(author: 'А.Г. Дугин'), brightness);
      expect(find.text('Статьи: 529'), findsOneWidget);
      await capture('author-articles-$suffix');
      await render(Scaffold(body: Builder(builder: (context) {
        return Center(
            child: TextButton(
          onPressed: () => showPlaybackSpeedSheet(context,
              initialValue: 1.25, onChanged: (_) async {}),
          child: const Text('Скорость воспроизведения'),
        ));
      })), brightness);
      await tester.tap(find.text('Скорость воспроизведения'));
      await tester.pumpAndSettle();
      await capture('speed-sheet-$suffix');
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
    }
    for (final brightness in Brightness.values) {
      final suffix = brightness.name;
      await render(const LibraryScreen(), brightness);
      await tester.scrollUntilVisible(find.byType(ArticleTile).first, 160,
          scrollable: find
              .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable))
              .first);
      final articleId =
          tester.widget<ArticleTile>(find.byType(ArticleTile).first).article.id;
      for (final favorite in [false, true]) {
        await tester.runAsync(
            () => DatabaseHelper.instance.setFavorite(articleId, favorite));
        await render(const LibraryScreen(), brightness);
        final row = find.byWidgetPredicate(
            (w) => w is ArticleTile && w.article.id == articleId);
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(tester.getCenter(row));
        await gesture.moveBy(const Offset(-24, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(-240, 0));
        await tester.pump();
        await capture('swipe-${favorite ? 'remove' : 'add'}-$suffix');
        // End the capture without releasing a committed swipe.
        await gesture.cancel();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pumpAndSettle();
      }
      await tester.runAsync(
          () => DatabaseHelper.instance.setFavorite(articleId, false));
    }
    SiteController.select(AppSite.apmw);
    await tester
        .runAsync(() => DatabaseHelper.instance.prepareSite(AppSite.apmw));
    for (final brightness in Brightness.values) {
      final suffix = brightness.name;
      await render(
          LibraryScreen(key: ValueKey('conference-$suffix')), brightness);
      expect(find.text('87 текстов'), findsOneWidget);
      await capture('apmw-$suffix');
      await tester.tap(find.text('Открытие'));
      await tester.pumpAndSettle();
      expect(find.text('6 текстов'), findsOneWidget);
      expect(find.text('Дьяволополис'), findsOneWidget);
      await capture('apmw-open-$suffix');
      await tester.tap(find.text('Звенигород · 15–16 октября 2011'));
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pumpAndSettle();
      expect(find.byType(ArticleScreen), findsOneWidget);
      await capture('apmw-guide-$suffix');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await render(
          ArticleScreen(key: ValueKey('paper-$suffix'), articleId: 1404015),
          brightness);
      await capture('apmw-paper-$suffix');
      await render(
          LibraryScreen(key: ValueKey('apmw-glass-$suffix')), brightness,
          style: InterfaceStyle.glass);
      await capture('apmw-glass-$suffix');
    }
    SiteController.select(AppSite.ft);
    await tester
        .runAsync(() => DatabaseHelper.instance.prepareSite(AppSite.ft));
    for (final brightness in Brightness.values) {
      final suffix = brightness.name;
      await render(LibraryScreen(key: ValueKey('ft-$suffix')), brightness);
      expect(find.text('19 текстов'), findsOneWidget);
      await capture('ft-$suffix');
      await tester.tap(find.text('> ОГЛАВЛЕНИЕ _'));
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pumpAndSettle();
      expect(find.byType(ArticleScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await render(
          ArticleScreen(key: ValueKey('lecture-$suffix'), articleId: 1500013),
          brightness);
      await capture('ft-reader-$suffix');
      await render(LibraryScreen(key: ValueKey('ft-glass-$suffix')), brightness,
          style: InterfaceStyle.glass);
      await capture('ft-glass-$suffix');
    }
    // Entering a merged lecture with just a progress fraction should open
    // inside the text even if there is no position saved for this screen.
    await tester.runAsync(() async {
      final sql = await DatabaseHelper.instance.database;
      await sql.delete('meta', where: "key='reader_position_v1:1500003'");
      await sql.update('articles', {'reading_progress': .57},
          where: 'id=1500003');
    });
    await render(
        const ArticleScreen(key: ValueKey('ft-resume'), articleId: 1500003),
        Brightness.dark);
    final scroll = tester.state<ScrollableState>(find
        .descendant(
            of: find.byType(ListView), matching: find.byType(Scrollable))
        .first);
    expect(scroll.position.pixels, greaterThan(1000));
    expect(scroll.position.pixels, lessThan(scroll.position.maxScrollExtent));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final db = DatabaseHelper.instance;
      expect((await db.getById(1500003))!.readingProgress, .57);
      await (await db.database)
          .update('articles', {'reading_progress': 0}, where: 'id=1500003');
      await db.close();
    });
  }, timeout: const Timeout(Duration(minutes: 3)));
}
