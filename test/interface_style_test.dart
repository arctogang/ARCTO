import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/models/article.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/theme/interface_style.dart';
import 'package:arcto_reader_app/widgets/glass_panel.dart';
import 'package:arcto_reader_app/widgets/article_tile.dart';
import 'package:arcto_reader_app/widgets/interface_style_button.dart';
import 'package:arcto_reader_app/widgets/site_background.dart';
import 'package:arcto_reader_app/screens/article_screen.dart';

void main() {
  setUpAll(() async {
    // Optional local visual QA uses real fonts; normal CI remains portable.
    if (Platform.environment['ARCTO_PREVIEW_DIR'] == null) return;
    for (final entry in {
      'Georgia': 'C:/Windows/Fonts/georgia.ttf',
      'Roboto':
          '${Platform.environment['FLUTTER_ROOT'] ?? 'flutter'}/bin/cache/artifacts/material_fonts/roboto-regular.ttf',
      'MaterialIcons':
          '${Platform.environment['FLUTTER_ROOT'] ?? 'flutter'}/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
    }.entries) {
      final file = File(entry.value);
      if (await file.exists()) {
        final loader = FontLoader(entry.key)
          ..addFont(
              Future.value(ByteData.sublistView(await file.readAsBytes())));
        await loader.load();
      }
    }
  });
  test('style persists, restores and falls back on unknown preference',
      () async {
    String? stored;
    InterfaceStylePreference create() => InterfaceStylePreference(
        read: () async => stored,
        write: (value) async {
          stored = value;
        });
    final first = create();
    await first.load();
    expect(first.value, InterfaceStyle.classic);
    await first.select(InterfaceStyle.glass);
    final reopened = create();
    await reopened.load();
    expect(reopened.value, InterfaceStyle.glass);
    stored = 'future-style';
    await reopened.load();
    expect(reopened.value, InterfaceStyle.classic);
    first.dispose();
    reopened.dispose();
  });
  test('failed preference save restores previous style and remains usable',
      () async {
    var fail = true;
    final p = InterfaceStylePreference(
        read: () async => null,
        write: (_) async {
          if (fail) throw StateError('disk full');
        });
    await expectLater(p.select(InterfaceStyle.glass), throwsStateError);
    expect(p.value, InterfaceStyle.classic);
    fail = false;
    await p.select(InterfaceStyle.glass);
    expect(p.value, InterfaceStyle.glass);
    p.dispose();
  });

  for (final dark in [false, true]) {
    for (final style in InterfaceStyle.values) {
      testWidgets(
          '${dark ? "dark" : "light"} ${style.name} surfaces render without overflow',
          (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final key = GlobalKey();
        final base =
            dark ? darkThemeFor(AppSite.arcto) : lightThemeFor(AppSite.arcto);
        await tester.pumpWidget(MaterialApp(
            theme: withInterfaceStyle(base, style),
            home: RepaintBoundary(key: key, child: _Preview())));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(BackdropFilter),
            style == InterfaceStyle.glass ? findsWidgets : findsNothing);
        final directory = Platform.environment['ARCTO_PREVIEW_DIR'];
        if (directory != null) {
          await tester.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final picture = await boundary.toImage();
            final bytes =
                await picture.toByteData(format: ui.ImageByteFormat.png);
            await File(
                    '$directory/${style.name}_${dark ? "dark" : "light"}.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            picture.dispose();
          });
        }
      });
    }
  }

  testWidgets('reader uses opaque surface and no glass blur in both themes',
      (tester) async {
    databaseFactory = databaseFactorySqflitePlugin;
    const channel = MethodChannel('com.tekartik.sqflite');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map? ?? {};
      switch (call.method) {
        case 'getDatabasesPath':
          return '/tmp/arcto-glass-reader';
        case 'openDatabase':
          return {'id': 1};
        case 'query':
          if ((args['sql'] as String? ?? '').contains('PRAGMA user_version')) {
            return [
              {'user_version': 9}
            ];
          }
          return [
            {
              'id': -1,
              'title': 'Глава',
              'text': 'Спокойный фон для чтения.',
              'favorite': 0
            }
          ];
        default:
          return null;
      }
    });
    for (final dark in [false, true]) {
      final theme = withInterfaceStyle(
          dark ? darkThemeFor(AppSite.arcto) : lightThemeFor(AppSite.arcto),
          InterfaceStyle.glass);
      await tester.pumpWidget(
          MaterialApp(theme: theme, home: const ArticleScreen(articleId: -1)));
      await tester.pumpAndSettle();
      expect(find.text('Спокойный фон для чтения.'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(SiteBackground), findsNothing);
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          theme.colorScheme.surface);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
    await DatabaseHelper.instance.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
}

class _Preview extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SiteBackground(
          child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
            title: const Text('Арктогея'),
            backgroundColor: Colors.transparent,
            actions: const [InterfaceStyleButton()]),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Text('Библиотека', style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 6),
          const Text('Тексты, к которым хочется возвращаться'),
          const SizedBox(height: 24),
          const GlassPanel(
              child: TextField(
                  decoration: InputDecoration(
                      hintText: 'Поиск по библиотеке',
                      prefixIcon: Icon(Icons.search)))),
          const SizedBox(height: 16),
          Wrap(spacing: 8, children: [
            FilterChip(
                label: const Text('Все тексты'),
                selected: true,
                onSelected: (_) {}),
            FilterChip(label: const Text('Философия'), onSelected: (_) {})
          ]),
          const SizedBox(height: 20),
          GlassPanel(
              blur: false,
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.auto_stories_outlined, size: 36),
                    const SizedBox(height: 16),
                    Text('Мои библиотеки',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 6),
                    const Text('Книги EPUB, FB2 и личные коллекции')
                  ])),
          const SizedBox(height: 20),
          for (final title in ['Философия и время', 'Заметки о культуре'])
            ArticleTile(
                article: Article(
                    id: 1,
                    title: title,
                    author: 'Библиотека Арктогеи',
                    source: '',
                    year: '',
                    text: '',
                    url: '',
                    readingProgress: .35),
                onTap: () {}),
        ]),
        bottomNavigationBar: Padding(
            padding: const EdgeInsets.all(12),
            child: GlassPanel(
                child: NavigationBar(destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.menu_book), label: 'Библиотека'),
              NavigationDestination(
                  icon: Icon(Icons.people_outline), label: 'Авторы'),
              NavigationDestination(
                  icon: Icon(Icons.bookmark_outline), label: 'Избранное')
            ]))),
      ));
}
