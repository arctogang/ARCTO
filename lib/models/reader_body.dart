import 'article.dart';
import 'app_site.dart';

/// Strip only exact repetitions of the displayed metadata on archived pages.
/// Imported chapters, the database, clipboard and exports keep their source.
String readerBody(Article article) {
  final original = article.text;
  final title = article.title.trim();
  if (article.id <= 0 || title.isEmpty) return original;
  var body = original;
  if (article.site == AppSite.arcto &&
      article.url.startsWith('https://arcto.apoliteia.ru/')) {
    final date = article.year.isEmpty ? '' : ' (${article.year})';
    const marker = ' / Web Archive';
    final cut =
        original.substring(0, original.length.clamp(0, 1024)).indexOf(marker);
    if (cut > 0) {
      String normalized(String value) =>
          value.replaceAll(RegExp(r'\s+'), ' ').trim();
      final prefix = normalized(original.substring(0, cut));
      for (final source in [
        article.source,
        article.source.replaceAll(',', ' / ')
      ]) {
        final metadata =
            [article.author, source].where((s) => s.isNotEmpty).join(' / ');
        if (prefix == normalized(title + date + metadata)) {
          body = original.substring(cut + marker.length).trimLeft();
          break;
        }
      }
    }
  }
  final end = body.indexOf('\n');
  if (end > 0 &&
      body.substring(0, end).trim().toLowerCase() == title.toLowerCase()) {
    body = body.substring(end + 1).trimLeft();
  }
  return body.isEmpty ? original : body;
}
