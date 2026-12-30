import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show compute, ValueNotifier;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/app_site.dart';
import '../models/article.dart';
import '../models/author_names.dart';
import '../models/user_library.dart';
import 'ft_reading.dart';

class DatabaseHelper {
  DatabaseHelper._internal();
  DatabaseHelper.forTesting(this._databasePath);
  String? _databasePath;
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static const int _dbVersion = 11;
  final changes = ValueNotifier<int>(0);

  /// Версия встроенного набора текстов каждой библиотеки.
  static const Map<AppSite, int> _assetVersions = {
    AppSite.arcto: 3,
    AppSite.lenin: 2,
    AppSite.golovin: 2,
    AppSite.rossia3: 3,
    AppSite.plato: 2,
    AppSite.dugin4pt: 2,
    AppSite.nbf: 1,
    AppSite.bu3: 1,
    AppSite.elements: 1,
    AppSite.med: 1,
    AppSite.barsuk: 1,
    AppSite.eown: 1,
    AppSite.urrealist: 1,
    AppSite.apmw: 1,
    AppSite.ft: 1,
  };

  /// Количество текстов во встроенных наборах. Позволяет показать счётчики
  /// на экране сайтов, не распаковывая огромный JSON каждой библиотеки.
  static const Map<AppSite, int> _assetCounts = {
    AppSite.arcto: 710,
    AppSite.lenin: 514,
    AppSite.golovin: 264,
    AppSite.rossia3: 787,
    AppSite.plato: 30,
    AppSite.dugin4pt: 16,
    AppSite.nbf: 2109,
    AppSite.bu3: 67,
    AppSite.elements: 151,
    AppSite.med: 3326,
    AppSite.barsuk: 357,
    AppSite.eown: 193,
    AppSite.urrealist: 25,
    AppSite.apmw: 87,
    AppSite.ft: 19,
  };

  static const Map<AppSite, String> _assets = {
    AppSite.arcto: 'assets/articles.json.xz',
    AppSite.lenin: 'assets/lenin_articles.json.xz',
    AppSite.golovin: 'assets/golovin_articles.json.xz',
    AppSite.rossia3: 'assets/rossia3_articles.json.xz',
    AppSite.plato: 'assets/plato_articles.json.xz',
    AppSite.dugin4pt: 'assets/dugin_4pt_articles.json.xz',
    AppSite.nbf: 'assets/nbf_articles.json.xz',
    AppSite.bu3: 'assets/bu3_articles.json.xz',
    AppSite.elements: 'assets/elements_articles.json.xz',
    AppSite.med: 'assets/med_articles.json.xz',
    AppSite.barsuk: 'assets/barsuk_articles.json.xz',
    AppSite.eown: 'assets/eown_articles.json.xz',
    AppSite.urrealist: 'assets/urrealist_articles.json.xz',
    AppSite.apmw: 'assets/apmw_articles.json.xz',
    AppSite.ft: 'assets/ft_articles.json.xz',
  };

  Future<Database>? _dbFuture;
  final Set<AppSite> _readySites = <AppSite>{};
  final Map<AppSite, Future<void>> _siteImports = <AppSite, Future<void>>{};

  Future<Database> get database {
    _dbFuture ??= _initDatabase();
    return _dbFuture!;
  }

  Future<Database> _initDatabase() async {
    final path =
        _databasePath ?? join(await getDatabasesPath(), 'arcto_reader.db');

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE articles (
            id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            author TEXT,
            source TEXT,
            year TEXT,
            text TEXT NOT NULL,
            url TEXT,
            cover_image TEXT,
            site TEXT NOT NULL DEFAULT 'arcto',
            favorite INTEGER NOT NULL DEFAULT 0,
            reading_progress REAL NOT NULL DEFAULT 0,
            last_opened INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await _createIndexes(db);
        await _createUserLibraries(db);
        await db.execute(
          'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE articles ADD COLUMN cover_image TEXT');
        }
        if (oldVersion < 3) {
          await db.execute(
            "ALTER TABLE articles ADD COLUMN site TEXT NOT NULL DEFAULT 'arcto'",
          );
        }
        if (oldVersion < 5) {
          await db.execute(
            'CREATE TABLE IF NOT EXISTS meta '
            '(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
        }
        if (oldVersion < 6) {
          await db.execute(
            'ALTER TABLE articles ADD COLUMN reading_progress REAL NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 7) {
          await _createIndexes(db);
        }
        if (oldVersion < 8) {
          await db.execute(
            'ALTER TABLE articles ADD COLUMN last_opened INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 9) await _createUserLibraries(db);
        if (oldVersion < 10) {
          await db.update(
            'articles',
            {'site': 'arcto_old'},
            where: "site = ? AND (url LIKE ? OR url LIKE ?)",
            whereArgs: [
              AppSite.arcto.key,
              'https://arctogaia.org.ru/%',
              'http://arctogaia.org.ru/%',
            ],
          );
        }
        if (oldVersion < 11) {
          const retired =
              "site = 'arcto_old' OR (site = 'arcto' AND (url LIKE 'https://arctogaia.org.ru/%' OR url LIKE 'http://arctogaia.org.ru/%' OR url LIKE 'https://www.arctogaia.org.ru/%' OR url LIKE 'http://www.arctogaia.org.ru/%'))";
          await db.execute(
              "DELETE FROM meta WHERE key IN (SELECT 'reader_position_v1:' || id FROM articles WHERE $retired)");
          await db.delete('articles', where: retired);
          await db.delete('meta',
              where: 'key = ?', whereArgs: ['import_arcto_old']);
        }
      },
    );
  }

  static Future<void> _createIndexes(Database db) async {
    // Все основные выборки сначала ограничиваются сайтом; составные индексы
    // заметно уменьшают работу SQLite на больших библиотеках.
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_site ON articles(site)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_site_title '
      'ON articles(site, title COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_site_author '
      'ON articles(site, author COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_site_source '
      'ON articles(site, source COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_site_favorite '
      'ON articles(site, favorite)',
    );
  }

  /// Готовит только запрошенную библиотеку. Раньше открытие базы сразу
  /// читало и импортировало все JSON (~94 МБ), даже если пользователь
  /// работал только с одним сайтом.
  Future<void> prepareSite(AppSite site) async {
    if (_readySites.contains(site)) return;

    final activeImport = _siteImports[site];
    if (activeImport != null) {
      await activeImport;
      return;
    }

    final future = _prepareSiteInternal(site);
    _siteImports[site] = future;
    try {
      await future;
    } finally {
      if (identical(_siteImports[site], future)) {
        _siteImports.remove(site);
      }
    }
  }

  Future<void> _prepareSiteInternal(AppSite site) async {
    final db = await database;
    final metaKey = 'import_${site.key}';
    final version = '${_assetVersions[site]}';
    final rows = await db.query(
      'meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [metaKey],
      limit: 1,
    );

    if (rows.isEmpty || rows.first['value'] != version) {
      await _importFromAsset(db, site, _assets[site]!);
      await db.insert(
        'meta',
        {'key': metaKey, 'value': version},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    if (site == AppSite.ft) await db.transaction(migrateFtReading);
    _readySites.add(site);
  }

  Future<void> _importFromAsset(
    Database db,
    AppSite site,
    String assetPath,
  ) async {
    final data = await rootBundle.load(assetPath);
    final compressed = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final List<dynamic> items = await compute(_decodeArticlesXz, compressed);

    // При обновлении встроенного архива сохраняем пользовательские поля
    // favorite/reading_progress, но обновляем сам текст и изображения.
    final existingRows = await db.query(
      'articles',
      columns: ['id'],
      where: 'site = ?',
      whereArgs: [site.key],
    );
    final existingIds = existingRows.map((row) => row['id'] as int).toSet();

    final batch = db.batch();
    for (final item in items) {
      final map = item as Map<String, dynamic>;
      final host =
          Uri.tryParse(map['url'] as String? ?? '')?.host.toLowerCase();
      if (site == AppSite.arcto &&
          (host == 'arctogaia.org.ru' || host == 'www.arctogaia.org.ru')) {
        continue;
      }
      final id = map['id'] as int;
      final values = <String, Object?>{
        'title': map['title'] ?? '',
        'author': map['author'] ?? '',
        'source': map['source'] ?? '',
        'year': map['year'] ?? '',
        'text': map['text'] ?? '',
        'url': map['url'] ?? '',
        'cover_image': map['cover_image'] ?? '',
        'site': site.key,
      };

      if (existingIds.contains(id)) {
        batch.update(
          'articles',
          values,
          where: 'id = ?',
          whereArgs: [id],
        );
      } else {
        batch.insert(
          'articles',
          {
            'id': id,
            ...values,
            'favorite': 0,
            'reading_progress': 0,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
    await batch.commit(noResult: true);
  }

  static List<dynamic> _decodeArticlesXz(Uint8List compressed) {
    final decoded = XZDecoder().decodeBytes(compressed);
    return jsonDecode(utf8.decode(decoded)) as List<dynamic>;
  }

  static Future<void> _createUserLibraries(Database db) async {
    await db.execute(
        "CREATE TABLE IF NOT EXISTS user_libraries (id TEXT PRIMARY KEY, name TEXT NOT NULL, description TEXT NOT NULL DEFAULT '')");
    await db.execute(
        'CREATE TABLE IF NOT EXISTS library_books (id INTEGER PRIMARY KEY AUTOINCREMENT, library_id TEXT NOT NULL, fingerprint TEXT NOT NULL, title TEXT NOT NULL, author TEXT NOT NULL, position INTEGER NOT NULL, UNIQUE(library_id, fingerprint))');
    await db.execute(
        'CREATE TABLE IF NOT EXISTS library_chapters (book_id INTEGER NOT NULL, article_id INTEGER NOT NULL UNIQUE, position INTEGER NOT NULL, PRIMARY KEY(book_id, position))');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_library_books ON library_books(library_id, position)');
  }

  Future<List<UserLibrary>> getUserLibraries() async {
    final db = await database;
    return (await db.query('user_libraries', orderBy: 'name COLLATE NOCASE'))
        .map(UserLibrary.fromMap)
        .toList();
  }

  Future<UserLibrary> createUserLibrary(String name,
      {String description = ''}) async {
    if (name.trim().isEmpty) throw ArgumentError('Введите название библиотеки');
    final db = await database;
    final library = UserLibrary(
        id: 'user_${DateTime.now().microsecondsSinceEpoch}',
        name: name.trim(),
        description: description.trim());
    await db.insert('user_libraries', library.toMap());
    notifyUserStateChanged();
    return library;
  }

  Future<int> importUserBooks(
      String libraryId, List<ImportedBook> books) async {
    final db = await database;
    final count = await db.transaction<int>((txn) async {
      if ((await txn
              .query('user_libraries', where: 'id = ?', whereArgs: [libraryId]))
          .isEmpty) {
        throw StateError('Библиотека не найдена');
      }
      var articleId = (await txn.rawQuery('SELECT MIN(id) AS n FROM articles'))
              .first['n'] as int? ??
          0;
      if (articleId > 0) articleId = 0;
      var position = ((await txn.rawQuery(
                      'SELECT MAX(position) AS n FROM library_books WHERE library_id = ?',
                      [libraryId]))
                  .first['n'] as int? ??
              -1) +
          1;
      var imported = 0;
      for (final book in books) {
        if (book.fingerprint.isEmpty || book.chapters.isEmpty) {
          throw ArgumentError('Книга не содержит глав или идентификатора');
        }
        if ((await txn.query('library_books',
                columns: ['id'],
                where: 'library_id = ? AND fingerprint = ?',
                whereArgs: [libraryId, book.fingerprint]))
            .isNotEmpty) {
          continue;
        }
        final bookId = await txn.insert('library_books', {
          'library_id': libraryId,
          'fingerprint': book.fingerprint,
          'title': book.title,
          'author': book.author,
          'position': position++
        });
        for (var i = 0; i < book.chapters.length; i++) {
          final chapter = book.chapters[i];
          articleId--;
          await txn.insert('articles', {
            'id': articleId,
            'site': 'user',
            'title': chapter.title,
            'author': book.author,
            'source': book.title,
            'text': chapter.text,
            'favorite': chapter.favorite ? 1 : 0,
            'reading_progress': chapter.progress.isFinite
                ? chapter.progress.clamp(0.0, 1.0)
                : 0.0
          });
          await txn.insert('library_chapters',
              {'book_id': bookId, 'article_id': articleId, 'position': i});
        }
        imported++;
      }
      return imported;
    });
    if (count > 0) notifyUserStateChanged();
    return count;
  }

  Future<List<Article>> getUserArticles(String libraryId,
      {String query = '', bool favoritesOnly = false}) async {
    final db = await database;
    final q = '%$query%';
    final rows = await db.rawQuery(
        'SELECT a.* FROM articles a JOIN library_chapters c ON c.article_id = a.id JOIN library_books b ON b.id = c.book_id WHERE b.library_id = ? ${favoritesOnly ? 'AND a.favorite = 1 ' : ''}AND (a.title LIKE ? OR a.text LIKE ? OR a.author LIKE ? OR b.title LIKE ?) ORDER BY b.position, c.position',
        [libraryId, q, q, q, q]);
    return rows.map(Article.fromMap).toList();
  }

  Future<LibraryImportPreview> exportUserLibrary(String libraryId) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn
          .query('user_libraries', where: 'id = ?', whereArgs: [libraryId]);
      if (rows.isEmpty) {
        throw StateError('Библиотека не найдена');
      }
      final library = UserLibrary.fromMap(rows.first);
      final books = <ImportedBook>[];
      for (final book in await txn.query('library_books',
          where: 'library_id = ?',
          whereArgs: [libraryId],
          orderBy: 'position')) {
        final chapters = await txn.rawQuery(
            'SELECT a.* FROM articles a JOIN library_chapters c ON c.article_id = a.id WHERE c.book_id = ? ORDER BY c.position',
            [book['id']]);
        books.add(ImportedBook(
            fingerprint: book['fingerprint'] as String,
            title: book['title'] as String,
            author: book['author'] as String,
            chapters: chapters
                .map((c) => ImportedChapter(
                    title: c['title'] as String,
                    text: c['text'] as String,
                    favorite: c['favorite'] == 1,
                    progress: (c['reading_progress'] as num).toDouble()))
                .toList()));
      }
      return LibraryImportPreview(
          name: library.name, description: library.description, books: books);
    });
  }

  Future<void> deleteUserLibrary(String libraryId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.rawDelete(
          'DELETE FROM articles WHERE id IN (SELECT c.article_id FROM library_chapters c JOIN library_books b ON b.id = c.book_id WHERE b.library_id = ?)',
          [libraryId]);
      await txn.rawDelete(
          'DELETE FROM library_chapters WHERE book_id IN (SELECT id FROM library_books WHERE library_id = ?)',
          [libraryId]);
      await txn.delete('library_books',
          where: 'library_id = ?', whereArgs: [libraryId]);
      await txn
          .delete('user_libraries', where: 'id = ?', whereArgs: [libraryId]);
    });
    notifyUserStateChanged();
  }

  Future<void> close() async {
    final pending = _dbFuture;
    if (pending != null) await (await pending).close();
    _dbFuture = null;
    _readySites.clear();
  }

  // --- Чтение ---

  /// Для списков не читаем ни полный текст, ни URL: карточка их не показывает.
  /// Это особенно важно для книг и статей размером в сотни тысяч символов.
  static const List<String> _listColumns = [
    'id',
    'title',
    'author',
    'source',
    'year',
    'cover_image',
    'site',
    'favorite',
    'reading_progress',
    'last_opened',
  ];

  static String _listOrder(AppSite site) =>
      site.keepsSourceOrder ? 'id' : 'title COLLATE NOCASE';

  Future<List<Article>> getAllArticles(AppSite site) async {
    await prepareSite(site);
    final db = await database;
    final rows = await db.query(
      'articles',
      columns: _listColumns,
      where: 'site = ?',
      whereArgs: [site.key],
      orderBy: _listOrder(site),
    );
    return rows.map((r) => Article.fromMap(r)).toList();
  }

  /// Reads the real latest opened item, including imported books. No schema change.
  Future<Article?> getMostRecentlyOpened() async {
    final db = await database;
    final rows = await db.query('articles',
        columns: _listColumns,
        where: 'last_opened > 0',
        orderBy: 'last_opened DESC, id DESC',
        limit: 1);
    return rows.isEmpty ? null : Article.fromMap(rows.first);
  }

  Future<Article?> getById(int id) async {
    final db = await database;
    final rows = await db.query(
      'articles',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Article.fromMap(rows.first);
  }

  Future<List<Article>> search(AppSite site, String query) async {
    await prepareSite(site);
    final db = await database;
    final q = '%$query%';
    final rows = await db.query(
      'articles',
      columns: _listColumns,
      where: 'site = ? AND (title LIKE ? OR text LIKE ? OR author LIKE ?)',
      whereArgs: [site.key, q, q, q],
      orderBy: _listOrder(site),
      limit: 200,
    );
    return rows.map((r) => Article.fromMap(r)).toList();
  }

  Future<List<Article>> getByAuthor(AppSite site, String author) async {
    final stats = await getAuthorStats(site);
    final bylines = stats[AuthorNames.display(author)]?.bylines;
    if (bylines == null) return [];
    final db = await database;
    final marks = List.filled(bylines.length, '?').join(',');
    final rows = await db.query(
      'articles',
      columns: _listColumns,
      where: 'site = ? AND author IN ($marks)',
      whereArgs: [site.key, ...bylines],
      orderBy: site == AppSite.ft ? 'id' : 'year, title COLLATE NOCASE',
    );
    return rows.map((r) => Article.fromMap(r)).toList();
  }

  Future<List<Article>> getBySource(AppSite site, String source) async {
    await prepareSite(site);
    final db = await database;
    final rows = await db.query(
      'articles',
      columns: _listColumns,
      where: 'site = ? AND source = ?',
      whereArgs: [site.key, source],
      orderBy: site.keepsSourceOrder ? 'id' : 'year, title COLLATE NOCASE',
    );
    return rows.map((r) => Article.fromMap(r)).toList();
  }

  Future<List<Article>> getFavorites(AppSite site) async {
    await prepareSite(site);
    final db = await database;
    final rows = await db.query(
      'articles',
      columns: _listColumns,
      where: 'site = ? AND favorite = 1',
      whereArgs: [site.key],
      orderBy: 'title COLLATE NOCASE',
    );
    return rows.map((r) => Article.fromMap(r)).toList();
  }

  Future<List<String>> getAuthors(AppSite site) async =>
      (await getAuthorStats(site)).keys.toList();

  Future<List<String>> getSources(AppSite site) async {
    await prepareSite(site);
    final db = await database;
    // Order conference sections by first appearance, with both author
    // directories grouped after the closing session.
    final order = site == AppSite.apmw
        ? "source = 'Об авторах', MIN(id)"
        : 'source COLLATE NOCASE';
    final rows = await db.rawQuery('''
      SELECT source FROM articles
      WHERE site = ? AND source IS NOT NULL AND source != ''
      GROUP BY source
      ORDER BY $order
    ''', [site.key]);
    return rows.map((r) => r['source'] as String).toList();
  }

  /// Счётчик на экране выбора сайтов не должен сам инициировать импорт.
  Future<int> countArticles(AppSite site) async {
    if (!_readySites.contains(site)) {
      return _assetCounts[site] ?? 0;
    }
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM articles WHERE site = ?',
      [site.key],
    );
    return (rows.first['c'] as int?) ?? (_assetCounts[site] ?? 0);
  }

  Future<Article?> getRandomArticle(AppSite site) async {
    await prepareSite(site);
    final db = await database;
    final rows = await db.query(
      'articles',
      columns: _listColumns,
      where: 'site = ?',
      whereArgs: [site.key],
      orderBy: 'RANDOM()',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Article.fromMap(rows.first);
  }

  /// Время последнего открытия статьи — для сортировки «недавно открытые».
  Future<void> markOpened(int id) async {
    final db = await database;
    await db.update(
      'articles',
      {'last_opened': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<String?> getMeta(String key) async {
    final db = await database;
    final rows = await db.query(
      'meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setMeta(String key, String value) async {
    final db = await database;
    await db.insert(
      'meta',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> saveReadingProgress(int id, double progress) async {
    if (!progress.isFinite) return;
    final db = await database;
    final value = progress.clamp(0.0, 1.0);
    await db.rawUpdate(
      'UPDATE articles SET reading_progress = ? '
      'WHERE id = ? AND reading_progress < ?',
      [value, id, value],
    );
    // Важно: не дёргаем глобальный changes на каждом scroll-throttle.
    // Иначе скрытые экраны перечитывают БД прямо во время прокрутки статьи.
  }

  Future<Map<String, double>> getAuthorsWithProgress(AppSite site) async =>
      (await getAuthorStats(site)).map((k, v) => MapEntry(k, v.progress));

  Future<Map<String, AuthorStats>> getAuthorStats(AppSite site) async {
    await prepareSite(site);
    final db = await database;
    final rows = await db.rawQuery(
      "SELECT author, SUM(reading_progress) AS total, COUNT(*) AS n FROM articles "
      "WHERE site = ? AND author IS NOT NULL AND author != '' "
      "GROUP BY author ORDER BY author COLLATE NOCASE",
      [site.key],
    );
    final groups = <String, AuthorStats>{};
    for (final row in rows) {
      final raw = row['author'] as String;
      final name = AuthorNames.display(raw);
      if (name.isEmpty) continue;
      final old = groups[name];
      final count = (old?.count ?? 0) + (row['n'] as int);
      final total = (old == null ? 0.0 : old.progress * old.count) +
          (row['total'] as num);
      groups[name] = (
        count: count,
        progress: total / count,
        bylines: [...?old?.bylines, raw]
      );
    }
    return groups;
  }

  Future<Map<String, double>> getAuthorProgress(AppSite site) =>
      getAuthorsWithProgress(site);

  // --- Пользовательское состояние ---

  void notifyUserStateChanged() {
    changes.value++;
  }

  Future<void> setFavorite(int id, bool favorite) async {
    final db = await database;
    await db.update(
      'articles',
      {'favorite': favorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    notifyUserStateChanged();
  }

  /// Обновляет встроенные тексты, сохраняя пользовательское состояние.
  Future<void> reimportFromAsset() async {
    final db = await database;
    _readySites.clear();
    _siteImports.clear();

    for (final entry in _assets.entries) {
      await _importFromAsset(db, entry.key, entry.value);
      await db.insert(
        'meta',
        {
          'key': 'import_${entry.key.key}',
          'value': '${_assetVersions[entry.key]}',
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (entry.key == AppSite.ft) await db.transaction(migrateFtReading);
      _readySites.add(entry.key);
    }
    notifyUserStateChanged();
  }
}
