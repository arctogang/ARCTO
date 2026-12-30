import 'article.dart';
import 'app_site.dart';

part 'notice_index.dart';

class ForeignAgentRecord {
  final String name;
  final String includedOn;
  final String fullName;
  const ForeignAgentRecord(this.name, this.includedOn, this.fullName);
  String get sourceUrl =>
      'https://minjust.gov.ru/ru/pages/reestr-inostryannykh-agentov/';
  String get naturalName {
    final parts = fullName.split(' ');
    return [parts[1], parts[2], parts[0]].join(' ');
  }

  String get authorNotice =>
      'Настоящий материал (информация) (произведён, распространён и (или) направлен) иностранным агентом ($fullName) либо касается деятельности иностранного агента ($fullName).';
  String get mentionNotice {
    final adjective = fullName.endsWith('на') ? 'признанная' : 'признанный';
    return '$fullName, $adjective в РФ иностранным агентом.';
  }
}

class ForeignAgentNotices {
  static const general = 'Присутствует контент от иностранных агентов';
  static const mentioned = 'В библиотеке упоминаются иностранные агенты';
  static const date = '20.11.2026';
  static bool containsNotices(AppSite site) => _bySite.containsKey(site);
  static bool containsAuthors(AppSite site) =>
      _bySite[site]?.keys.any(_authors.containsKey) ?? false;

  static final _spaces = RegExp(r'\s+');
  static String _normalize(String value) =>
      value.toLowerCase().replaceAll('ё', 'е').replaceAll(_spaces, ' ').trim();
  static final _names = <String, ForeignAgentRecord>{
    for (final record in _records.values) ...{
      _normalize(record.fullName): record,
      _normalize(record.naturalName): record,
    },
    for (final id in [393, 631, 681])
      _normalize(_records[id]!.name): _records[id]!,
  };
  static ForeignAgentRecord? forAuthor(String author) =>
      _names[_normalize(author)];

  static bool isQuotation(Article article) =>
      article.site == AppSite.eown &&
      article.id == 1200040 &&
      article.author == 'Б. Гребенщиков';

  static ForeignAgentRecord? authorOf(Article article) {
    if (isQuotation(article)) return null;
    final id = _authors[article.id];
    if (id != null &&
        (_bySite[article.site]?[article.id]?.contains(id) ?? false)) {
      final record = _records[id]!;
      if (_normalize(record.name) == _normalize(article.author)) return record;
    }
    return forAuthor(article.author);
  }

  // Imported books have negative ids. Use exact full names, never a surname.
  static final _words = RegExp(r'[а-яa-z]+(?:-[а-яa-z]+)*');
  static final _first = _names.keys.map((s) => s.split(' ').first).toSet();
  static final _cache = Expando<List<ForeignAgentRecord>>();
  static List<ForeignAgentRecord> _fromText(Article article) {
    final result = <ForeignAgentRecord>{};
    for (final part in [article.title, article.text]) {
      final s = _normalize(part);
      String? one, two;
      var end = -1;
      for (final match in _words.allMatches(s)) {
        if (end + 1 != match.start || end < 0 || s[end] != ' ') {
          one = null;
          two = null;
        }
        final word = match[0]!;
        if (two != null && _first.contains(two)) {
          final r = _names['$two $word'];
          if (r != null) result.add(r);
        }
        if (one != null && _first.contains(one)) {
          final r = _names['$one $two $word'];
          if (r != null) result.add(r);
        }
        one = two;
        two = word;
        end = match.end;
      }
    }
    return result.toList();
  }

  static List<ForeignAgentRecord> mentions(Article article) {
    final author = authorOf(article);
    final indexed = _bySite[article.site]?[article.id];
    if (indexed != null) {
      return [
        for (final id in indexed)
          if (_records[id] != author &&
              id != _authors[article.id] &&
              (article.id != 1200040 || id != 631 || isQuotation(article)))
            _records[id]!
      ];
    }
    if (article.id >= 0) return const [];
    return (_cache[article] ??= _fromText(article))
        .where((r) => r != author)
        .toList();
  }

  static ForeignAgentRecord? forArticle(Article article) =>
      authorOf(article) ?? mentions(article).firstOrNull;
  static String? label(Article article) {
    if (authorOf(article) != null) {
      return 'Автор включён в реестр иностранных агентов';
    }
    if (mentions(article).isNotEmpty) return 'Упоминание иностранного агента';
    return null;
  }
}
