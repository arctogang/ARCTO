class UserLibrary {
  final String id;
  final String name;
  final String description;
  const UserLibrary(
      {required this.id, required this.name, this.description = ''});
  factory UserLibrary.fromMap(Map<String, dynamic> m) => UserLibrary(
      id: m['id'] as String,
      name: m['name'] as String,
      description: m['description'] as String? ?? '');
  Map<String, dynamic> toMap() =>
      {'id': id, 'name': name, 'description': description};
}

class ImportedChapter {
  final String title;
  final String text;
  final bool favorite;
  final double progress;
  const ImportedChapter(
      {required this.title,
      required this.text,
      this.favorite = false,
      this.progress = 0});
  Map<String, dynamic> toMap() => {
        'title': title,
        'text': text,
        'favorite': favorite,
        'progress': progress
      };
}

class ImportedBook {
  final String fingerprint;
  final String title;
  final String author;
  final List<ImportedChapter> chapters;
  const ImportedBook(
      {required this.fingerprint,
      required this.title,
      this.author = '',
      required this.chapters});
  Map<String, dynamic> toMap() => {
        'fingerprint': fingerprint,
        'title': title,
        'author': author,
        'chapters': chapters.map((c) => c.toMap()).toList()
      };
}

class LibraryImportPreview {
  final String name;
  final String description;
  final List<ImportedBook> books;
  final List<String> warnings;
  const LibraryImportPreview(
      {required this.name,
      this.description = '',
      required this.books,
      this.warnings = const []});
}
