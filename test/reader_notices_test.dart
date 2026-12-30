import 'dart:io';
import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/models/article.dart';
import 'package:arcto_reader_app/models/foreign_agent_notice.dart';
import 'package:arcto_reader_app/models/reader_body.dart';
import 'package:arcto_reader_app/widgets/article_heading.dart';
import 'package:arcto_reader_app/widgets/foreign_agent_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Article article(int id,
        {String text = '', String author = '', AppSite site = AppSite.arcto}) =>
    Article(
        id: id,
        title: 'Заголовок',
        year: '2000',
        author: author,
        source: 'FAQ',
        text: text,
        url: 'https://arcto.apoliteia.ru/article/9/a',
        site: site);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('reader hides only a verified archive prefix and duplicated first line',
      () {
    const prefix = 'Заголовок (2000)Автор / FAQ / Web Archive';
    const original = '$prefixЗаголовок\nСтатья';
    final a = article(42, author: 'Автор', text: original);
    expect(readerBody(a), 'Статья');
    expect(a.text, original);
    expect(readerBody(article(-9, author: 'Автор', text: original)), original);
    expect(readerBody(article(12, author: 'Другой', text: original)), original);
    expect(readerBody(article(10, text: 'Заголовок — начало\nТекст')),
        startsWith('Заголовок'));
  });
  test('archive metadata with two sources and missing author', () {
    final a = Article(
        id: 12,
        title: 'Статья',
        source: 'FAQ,Элементы',
        author: '',
        text: 'Статья (2001)FAQ / Элементы / Web ArchiveНачало',
        year: '2001',
        url: 'https://arcto.apoliteia.ru/article/12');
    expect(readerBody(a), 'Начало');
  });
  test(
      'notice index distinguishes libraries, authors and mentions without loading bodies',
      () {
    expect(ForeignAgentNotices.containsNotices(AppSite.plato), isFalse);
    expect(ForeignAgentNotices.containsNotices(AppSite.barsuk), isFalse);
    expect(ForeignAgentNotices.containsNotices(AppSite.arcto), isTrue);
    expect(ForeignAgentNotices.containsAuthors(AppSite.arcto), isFalse);
    expect(ForeignAgentNotices.containsAuthors(AppSite.med), isTrue);
    expect(ForeignAgentNotices.mentions(article(821)), hasLength(2));
    expect(
        ForeignAgentNotices.mentions(article(821, site: AppSite.nbf)), isEmpty);
    expect(
        ForeignAgentNotices.forArticle(
            article(1003722, site: AppSite.med, author: 'Николай Петров')),
        isNull);
    final a = article(1003744, site: AppSite.med, author: 'Олег Кашин');
    expect(ForeignAgentNotices.authorOf(a)?.authorNotice,
        contains('Кашин Олег Владимирович'));
    expect(ForeignAgentNotices.mentions(a).single.name, 'Василий Жарков');
  });
  test('personal chapters match separate words and do not duplicate authors',
      () {
    final a = article(-21,
        author: 'Олег Кашин',
        text: 'Олег Кашин. Борис Гребенщиков. Борис Гребенщиков.');
    expect(ForeignAgentNotices.mentions(a).single.name, 'Борис Гребенщиков');
    expect(
        ForeignAgentNotices.mentions(
            article(-22, text: 'Кашин. Олег Кашинский. Олег, Кашин.')),
        isEmpty);
  });
  testWidgets('article notice precedes heading and cannot be dismissed',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: ArticleHeading(
                    article: article(1003744,
                        site: AppSite.med, author: 'Олег Кашин'))))));
    expect(find.byType(ForeignAgentNotice), findsNWidgets(2));
    expect(find.byIcon(Icons.close), findsNothing);
    expect(
        tester.getTopLeft(find.byType(ForeignAgentNotice).first).dy,
        lessThan(tester
            .getTopLeft(find.byKey(const ValueKey('article-heading-title')))
            .dy));
    expect(tester.takeException(), isNull);
  });
  testWidgets('dismissal survives database reopen independently per library',
      (tester) async {
    final helper = DatabaseHelper.instance;
    await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final dir = await Directory.systemTemp.createTemp('reader_notice_test');
      await databaseFactory.setDatabasesPath(dir.path);
      await helper.database;
    });
    Future<void> wait() async {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
    }

    Future<void> show(String site) async {
      await tester.pumpWidget(MaterialApp(
          home:
              Scaffold(body: LibraryNotice(library: site, hasAuthors: true))));
      await wait();
    }

    await show('med');
    await tester.tap(find.byIcon(Icons.close));
    await wait();
    expect(find.text(ForeignAgentNotices.general), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(helper.close);
    await show('med');
    expect(find.text(ForeignAgentNotices.general), findsNothing);
    await show('nbf');
    expect(find.text(ForeignAgentNotices.general), findsOneWidget);
    await tester.runAsync(helper.close);
  });
}
