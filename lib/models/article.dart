import 'app_site.dart';

class Article {
  final int id;
  final String title;
  final String author;
  final String source;
  final String year;
  final String text;
  final String url;
  final String coverImage;
  final AppSite site;
  final bool favorite;
  final double readingProgress;
  final int lastOpened;

  Article({
    required this.id,
    required this.title,
    required this.author,
    required this.source,
    required this.year,
    required this.text,
    required this.url,
    this.coverImage = '',
    this.site = AppSite.arcto,
    this.favorite = false,
    this.readingProgress = 0,
    this.lastOpened = 0,
  });

  factory Article.fromMap(Map<String, dynamic> map) {
    return Article(
      readingProgress:
          (map['reading_progress'] as num? ?? 0).toDouble().clamp(0, 1),
      id: map['id'] as int,
      title: map['title'] as String? ?? '',
      author: map['author'] as String? ?? '',
      source: map['source'] as String? ?? '',
      year: map['year'] as String? ?? '',
      text: map['text'] as String? ?? '',
      url: map['url'] as String? ?? '',
      coverImage: map['cover_image'] as String? ?? '',
      site: AppSiteInfo.fromKey(map['site'] as String? ?? 'arcto'),
      favorite: (map['favorite'] as int? ?? 0) == 1,
      lastOpened: map['last_opened'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'reading_progress': readingProgress,
      'id': id,
      'title': title,
      'author': author,
      'source': source,
      'year': year,
      'text': text,
      'url': url,
      'cover_image': coverImage,
      'site': site.key,
      'favorite': favorite ? 1 : 0,
      'last_opened': lastOpened,
    };
  }

  String get preview {
    final clean = text.replaceAll('\n', ' ').trim();
    if (clean.length <= 160) return clean;
    return '${clean.substring(0, 160)}…';
  }
}
