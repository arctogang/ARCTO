import 'dart:io';

import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/models/user_library.dart';
import 'package:arcto_reader_app/screens/authors_screen.dart';
import 'package:arcto_reader_app/screens/favorites_screen.dart';
import 'package:arcto_reader_app/screens/user_libraries_screen.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final helper = DatabaseHelper.instance;
  const originalText = 'Исходный текст без изменений';
  late UserLibrary library;
  late int chapterId;
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final directory = await Directory.systemTemp.createTemp('arcto_swipe_');
    await databaseFactory.setDatabasesPath(directory.path);
    SiteController.current.value = AppSite.arcto;
    await helper.prepareSite(AppSite.arcto);
    final db = await helper.database;
    await db.insert('articles', {
      'id': 900007,
      'title': 'Проверка свайпа',
      'author': 'Тест свайпа',
      'text': originalText,
      'site': 'arcto',
      'reading_progress': .65,
    });
    library = await helper.createUserLibrary('Книги для проверки свайпа');
    await helper.importUserBooks(library.id, const [
      ImportedBook(
        fingerprint: 'swipe-book',
        title: 'Книга',
        author: 'Автор',
        chapters: [
          ImportedChapter(
              title: 'Глава свайпа', text: originalText, progress: .45)
        ],
      )
    ]);
    chapterId = (await helper.getUserArticles(library.id)).single.id;
  });
  tearDownAll(helper.close);

  testWidgets(
      'real lists persist swipe state, filter removal, chapters and export',
      (tester) async {
    Future<void> settle() async {
      for (var i = 0; i < 2; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pumpAndSettle();
      }
    }

    Future<void> render(Widget screen) async {
      await tester.pumpWidget(
          MaterialApp(theme: lightThemeFor(AppSite.arcto), home: screen));
      await settle();
    }

    Future<void> swipe(int id, {bool left = true}) async {
      final row = find.byKey(ValueKey('favorite-swipe-$id'));
      await tester.ensureVisible(row);
      await tester.drag(row, Offset(left ? -600 : 600, 0));
      await tester.pumpAndSettle();
      await settle();
    }

    await render(const AuthorArticlesScreen(author: 'Тест свайпа'));
    await swipe(900007);
    var article = await tester.runAsync(() => helper.getById(900007));
    expect(article!.favorite, isTrue);
    expect(article.text, originalText);
    expect(article.readingProgress, .65);
    await render(const FavoritesScreen());
    expect(find.text('Проверка свайпа'), findsOneWidget);
    await swipe(900007, left: false);
    expect((await tester.runAsync(() => helper.getById(900007)))!.favorite,
        isFalse);
    expect(find.text('Проверка свайпа'), findsNothing);
    expect(find.text('Пока ничего не добавлено'), findsOneWidget);
    expect((await tester.runAsync(() => helper.getById(900007)))!.favorite,
        isFalse);
    await render(const AuthorArticlesScreen(author: 'Тест свайпа'));
    await swipe(900007);
    await tester.pumpWidget(const SizedBox());
    await settle();
    await tester.runAsync(helper.close);
    article = await tester.runAsync(() => helper.getById(900007));
    expect(article!.favorite, isTrue);
    expect(article.readingProgress, .65);
    await render(const UserLibrariesScreen());
    await tester.tap(find.text(library.name));
    await tester.pumpAndSettle();
    await settle();
    await swipe(chapterId);
    var chapter = await tester.runAsync(() => helper.getById(chapterId));
    expect(chapter!.favorite, isTrue);
    expect(chapter.readingProgress, .45);
    expect(chapter.text, originalText);
    await tester.tap(find.text('Только избранное'));
    await settle();
    await swipe(chapterId, left: false);
    expect(find.text('Глава свайпа'), findsNothing);
    // Removing a favorite filters the row; it does not delete the book chapter.
    expect(
        (await tester.runAsync(() => helper.getUserArticles(library.id)))!
            .length,
        1);
    await tester.tap(find.text('Только избранное'));
    await settle();
    await swipe(chapterId);
    final exported =
        await tester.runAsync(() => helper.exportUserLibrary(library.id));
    expect(exported!.books.single.chapters.single.favorite, isTrue);
    expect(exported.books.single.chapters.single.progress, .45);
    await tester.pumpWidget(const SizedBox());
    await settle();
    await tester.runAsync(helper.close);
    chapter = await tester.runAsync(() => helper.getById(chapterId));
    expect(chapter!.favorite, isTrue);
    expect(chapter.readingProgress, .45);
    expect(tester.takeException(), isNull);
    await tester.runAsync(helper.close);
  });
}
