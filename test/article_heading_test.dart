import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/models/article.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/widgets/article_heading.dart';
import 'package:arcto_reader_app/widgets/author_list_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Article article(
        {String title = 'Заголовок статьи',
        String author = 'Автор',
        String source = 'Раздел журнала',
        String year = '2002'}) =>
    Article(
        id: 1,
        title: title,
        author: author,
        source: source,
        year: year,
        text: 'Полный исходный текст',
        url: '');

void main() {
  testWidgets(
      'heading separates source, title, author and year without changing data',
      (tester) async {
    final item =
        article(title: '  Длинный\n заголовок  ', author: ' А.  Автор ');
    await tester.pumpWidget(MaterialApp(
        theme: lightThemeFor(AppSite.arcto),
        home: Scaffold(body: ArticleHeading(article: item))));
    expect(
        tester
            .widget<SelectableText>(
                find.byKey(const ValueKey('article-heading-title')))
            .data,
        'Длинный заголовок');
    expect(
        tester
            .widget<SelectableText>(
                find.byKey(const ValueKey('article-heading-author')))
            .data,
        'А. Автор');
    expect(find.text('Раздел журнала'), findsOneWidget);
    expect(find.text('2002'), findsOneWidget);
    expect(item.title, '  Длинный\n заголовок  ');
    expect(item.author, ' А.  Автор ');
    expect(item.text, 'Полный исходный текст');
  });

  testWidgets('missing metadata creates no empty byline or source row',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ArticleHeading(
                article:
                    article(title: '', author: '', source: '', year: '')))));
    expect(find.text('Без названия'), findsOneWidget);
    expect(find.byKey(const ValueKey('article-heading-author')), findsNothing);
    expect(find.byKey(const ValueKey('article-heading-source')), findsNothing);
    expect(find.byKey(const ValueKey('article-heading-year')), findsNothing);
  });

  testWidgets(
      'long headings and author names wrap at 200 percent in both themes',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final theme in [
      lightThemeFor(AppSite.arcto),
      darkThemeFor(AppSite.arcto)
    ]) {
      final item = article(
          title: List.filled(15, 'Длинный заголовок').join(' '),
          author: List.filled(6, 'Длинное имя автора').join(' '),
          source: List.filled(8, 'Название издания').join(' '));
      await tester.pumpWidget(MaterialApp(
          theme: theme,
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!),
          home: Scaffold(
              body: SingleChildScrollView(
                  child: Column(children: [
            ArticleHeading(article: item),
            AuthorListTile(author: item.author, progress: .65, onTap: () {}),
          ])))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final title = tester.widget<SelectableText>(
          find.byKey(const ValueKey('article-heading-title')));
      expect(title.style!.color, theme.colorScheme.onSurface);
      expect(title.data, contains('Длинный заголовок'));
    }
  });

  testWidgets(
      'author initials handle punctuation and preserve the original name',
      (tester) async {
    for (final name in [
      'А.Г. Дугин',
      '  Евгений   Головин ',
      '«Автор»',
      '李 白',
      '...'
    ]) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body:
                  AuthorListTile(author: name, progress: .45, onTap: () {}))));
      expect(find.text(name), findsOneWidget);
      expect(find.text('45%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
