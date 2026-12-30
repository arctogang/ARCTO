import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/models/article_sort.dart';
import 'package:arcto_reader_app/models/startup_shuffle.dart';
import 'package:arcto_reader_app/screens/library_screen.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/theme/interface_style.dart';
import 'package:arcto_reader_app/widgets/article_tile.dart';
import 'package:arcto_reader_app/widgets/dugin_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  testWidgets(
      'classic cover and search scroll out and last article is fully visible',
      (tester) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final previousSite = SiteController.current.value;
    final previousSort = SortController.order.value;
    final previousShuffle = StartupShuffle.active.value;
    SiteController.current.value = AppSite.dugin4pt;
    SortController.order.value = ArticleSort.standard;
    StartupShuffle.active.value = false;
    databaseFactory = databaseFactorySqflitePlugin;
    const channel = MethodChannel('com.tekartik.sqflite');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map? ?? {};
      final sql = args['sql'] as String? ?? '';
      switch (call.method) {
        case 'getDatabasesPath':
          return '/tmp/arcto-classic-scroll';
        case 'openDatabase':
          return {'id': 1};
        case 'query':
          if (sql.contains('PRAGMA user_version')) {
            return [
              {'user_version': 10}
            ];
          }
          if (sql.contains('meta')) {
            return [
              {'value': '2'}
            ];
          }
          if (sql.contains('last_opened > 0')) return <Map<String, Object?>>[];
          if (sql.contains('DISTINCT')) return <Map<String, Object?>>[];
          return List.generate(
              40,
              (i) => <String, Object?>{
                    'id': 100 + i,
                    'title': 'Статья $i',
                    'author': 'Автор',
                    'source': '',
                    'year': '2000',
                    'site': AppSite.dugin4pt.key,
                    'favorite': 0,
                  });
        default:
          return null;
      }
    });
    addTearDown(() async {
      await DatabaseHelper.instance.close();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      SiteController.current.value = previousSite;
      SortController.order.value = previousSort;
      StartupShuffle.active.value = previousShuffle;
    });
    await tester
        .runAsync(() => DatabaseHelper.instance.prepareSite(AppSite.dugin4pt));
    await tester.pumpWidget(MaterialApp(
      theme: withInterfaceStyle(
          lightThemeFor(AppSite.dugin4pt), InterfaceStyle.classic),
      home: const LibraryScreen(),
    ));
    // Let platform channel replies cross the test's fake async boundary.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpAndSettle();
    expect(find.byType(DuginHeader).hitTestable(), findsOneWidget);
    final scroll =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.byType(DuginHeader).hitTestable(), findsNothing);
    expect(find.byType(TextField).hitTestable(), findsNothing);
    final last = find.ancestor(
        of: find.text('Статья 39'), matching: find.byType(ArticleTile));
    expect(last, findsOneWidget);
    expect(tester.getBottomLeft(last).dy, lessThanOrEqualTo(700));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 180));
    await tester.pumpAndSettle();
    expect(scroll.pixels, greaterThan(0));
    expect(find.byType(DuginHeader).hitTestable(), findsOneWidget);
    expect(find.byType(TextField).hitTestable(), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byType(DuginHeader).hitTestable(), findsNothing);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.byType(DuginHeader).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
