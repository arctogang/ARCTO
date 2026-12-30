import 'package:arcto_reader_app/models/article.dart';
import 'package:arcto_reader_app/models/article_sort.dart';
import 'package:flutter_test/flutter_test.dart';

Article a(int id, String title, String year,
        {double progress = 0, int opened = 0}) =>
    Article(
      id: id,
      title: title,
      author: '',
      source: '',
      year: year,
      text: '',
      url: '',
      readingProgress: progress,
      lastOpened: opened,
    );

void main() {
  test('publicationKey', () {
    expect(publicationKey('2005'), 2005 * 100000000);
    expect(publicationKey('12.03.2020'), 202003120000);
    expect(publicationKey('05.06.20 [14:30]'), 202006051430);
    expect(publicationKey('пер. А.Н. Егунова'), isNull);
    expect(publicationKey(''), isNull);
  });

  final list = [
    a(1, 'Бета', '2001', progress: 1, opened: 5),
    a(2, 'альфа', '', progress: 0.3, opened: 9),
    a(3, '«Ёж»', '15.01.2010'),
    a(4, 'Гамма', '1999', progress: 0.5),
  ];

  List<int> ids(ArticleSort s) =>
      sortArticles(list, s).map((x) => x.id).toList();

  test('orders', () {
    expect(ids(ArticleSort.standard), [1, 2, 3, 4]);
    expect(ids(ArticleSort.dateNewest), [2, 3, 1, 4]);
    expect(ids(ArticleSort.dateOldest), [2, 4, 1, 3]);
    expect(ids(ArticleSort.alphabet), [2, 1, 4, 3]);
    expect(ids(ArticleSort.readFirst), [1, 4, 2, 3]);
    expect(ids(ArticleSort.recentFirst), [2, 1, 4, 3]);
  });

  test('numbered chapters in the author list respect work and explicit sort',
      () {
    Article chapter(int n, String source) => Article(
        id: n,
        title: 'Глава $n. Текст',
        source: source,
        year: '1990',
        author: 'Автор',
        text: '',
        url: '');
    final items = [
      chapter(1, 'Книга'),
      chapter(10, 'Книга'),
      chapter(8, 'Другая'),
      chapter(2, 'Книга')
    ];
    expect(sortAuthorArticles(items, ArticleSort.standard).map((a) => a.id),
        [1, 2, 8, 10]);
    expect(items.map((a) => a.id), [1, 10, 8, 2]);
    expect(sortAuthorArticles(items, ArticleSort.alphabet),
        sortArticles(items, ArticleSort.alphabet));
  });
}
