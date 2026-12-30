import 'package:flutter/material.dart';

import 'article.dart';

/// Порядок списков статей, выбирается кнопкой «Сортировка».
enum ArticleSort {
  standard('Как в библиотеке', Icons.sort),
  dateNewest('По дате: сначала новые', Icons.calendar_month),
  dateOldest('По дате: сначала старые', Icons.history),
  alphabet('По алфавиту', Icons.sort_by_alpha),
  readFirst('Сначала прочитанные', Icons.done_all),
  recentFirst('Сначала недавно открытые', Icons.schedule);

  final String label;
  final IconData icon;
  const ArticleSort(this.label, this.icon);

  static ArticleSort fromName(String? name) => ArticleSort.values.firstWhere(
        (s) => s.name == name,
        orElse: () => ArticleSort.standard,
      );
}

class SortController {
  SortController._();

  static final ValueNotifier<ArticleSort> order =
      ValueNotifier(ArticleSort.standard);
}

final _fullDate = RegExp(
  r'(\d{1,2})\.(\d{1,2})\.(\d{2,4})(?:\D+(\d{1,2}):(\d{2}))?',
);
final _yearOnly = RegExp(r'(?<!\d)(1[5-9]\d\d|20\d\d)(?!\d)');

/// Числовой ключ даты публикации из поля year («2005», «12.03.2020»,
/// «05.06.20 [14:30]»); null — даты нет.
int? publicationKey(String year) {
  final full = _fullDate.firstMatch(year);
  if (full != null) {
    var y = int.parse(full.group(3)!);
    if (y < 100) y += y > 50 ? 1900 : 2000;
    final m = int.parse(full.group(2)!);
    final d = int.parse(full.group(1)!);
    final hh = int.tryParse(full.group(4) ?? '') ?? 0;
    final mm = int.tryParse(full.group(5) ?? '') ?? 0;
    return ((y * 100 + m) * 100 + d) * 10000 + hh * 100 + mm;
  }
  final y = _yearOnly.firstMatch(year);
  if (y != null) return int.parse(y.group(1)!) * 100000000;
  return null;
}

String _titleKey(Article a) => a.title
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceFirst(RegExp(r'^[^0-9a-zа-я]+'), '');

int _byTitle(Article a, Article b) => _titleKey(a).compareTo(_titleKey(b));

/// Возвращает новый список; для [ArticleSort.standard] порядок не меняется.
List<Article> sortArticles(List<Article> articles, ArticleSort sort) {
  if (sort == ArticleSort.standard) return articles;
  final list = List<Article>.of(articles);
  switch (sort) {
    case ArticleSort.dateNewest:
    case ArticleSort.dateOldest:
      final keys = {for (final a in list) a.id: publicationKey(a.year)};
      final sign = sort == ArticleSort.dateNewest ? -1 : 1;
      list.sort((a, b) {
        final ka = keys[a.id], kb = keys[b.id];
        // Статьи без даты — в начале списка.
        if (ka == null || kb == null) {
          if (ka != kb) return ka == null ? -1 : 1;
          return _byTitle(a, b);
        }
        final c = sign * ka.compareTo(kb);
        return c != 0 ? c : _byTitle(a, b);
      });
    case ArticleSort.alphabet:
      list.sort(_byTitle);
    case ArticleSort.readFirst:
      list.sort((a, b) {
        final c = b.readingProgress.compareTo(a.readingProgress);
        return c != 0 ? c : _byTitle(a, b);
      });
    case ArticleSort.recentFirst:
      list.sort((a, b) {
        final c = b.lastOpened.compareTo(a.lastOpened);
        return c != 0 ? c : _byTitle(a, b);
      });
    case ArticleSort.standard:
      break;
  }
  return list;
}

// SQL sorts chapter numbers as strings. Reorder only the numbered slots of
// the same work, leaving other titles and the user's explicit sort unchanged.
final _chapter =
    RegExp(r'^\s*(глава|часть|раздел)\s+([0-9]{1,6})\b', caseSensitive: false);
List<Article> sortAuthorArticles(List<Article> articles, ArticleSort sort) {
  if (sort != ArticleSort.standard) return sortArticles(articles, sort);
  final slots = <(String, String, String), List<int>>{};
  final numbers = <int, int>{};
  for (var i = 0; i < articles.length; i++) {
    final a = articles[i];
    final match = _chapter.firstMatch(a.title);
    if (match == null || a.source.isEmpty) continue;
    final key = (a.source, a.year, match[1]!.toLowerCase());
    (slots[key] ??= []).add(i);
    numbers[i] = int.parse(match[2]!);
  }
  if (slots.isEmpty) return articles;
  final result = List<Article>.of(articles);
  for (final indices in slots.values) {
    final order = indices.toList()
      ..sort((a, b) {
        final c = numbers[a]!.compareTo(numbers[b]!);
        return c == 0 ? a.compareTo(b) : c;
      });
    for (var i = 0; i < indices.length; i++) {
      result[indices[i]] = articles[order[i]];
    }
  }
  return result;
}
