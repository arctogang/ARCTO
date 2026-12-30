import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:arcto_reader_app/services/book_import_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/models/user_library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Directory temp;
  late DatabaseHelper helper;
  setUp(() async {
    databaseFactory = databaseFactoryFfi;
    temp = await Directory.systemTemp.createTemp('arcto_test_');
    helper = DatabaseHelper.forTesting('${temp.path}/reader.db');
  });
  tearDown(() async {
    await helper.close();
    await temp.delete(recursive: true);
  });
  const book = ImportedBook(
      fingerprint: 'book-1',
      title: 'Book',
      author: 'Author',
      chapters: [
        ImportedChapter(title: 'Z first', text: 'needle original text'),
        ImportedChapter(title: 'A second', text: 'second chapter'),
      ]);

  test('import, search, state, dedupe, export and reopen retain chapter order',
      () async {
    final library = await helper.createUserLibrary('Personal');
    expect(await helper.importUserBooks(library.id, [book]), 1);
    var chapters = await helper.getUserArticles(library.id);
    expect(chapters.map((c) => c.title), ['Z first', 'A second']);
    expect(chapters.every((c) => c.id < 0), isTrue);
    final firstId = chapters.first.id;
    await helper.setFavorite(firstId, true);
    await helper.saveReadingProgress(firstId, .65);
    await helper.markOpened(firstId);
    expect(await helper.importUserBooks(library.id, [book]), 0);
    expect(
        (await helper.getUserArticles(library.id, query: 'needle')).single.id,
        firstId);
    expect(
        (await helper.getUserArticles(library.id, favoritesOnly: true))
            .single
            .id,
        firstId);
    final exported = await helper.exportUserLibrary(library.id);
    expect(exported.books.single.chapters.first.text, 'needle original text');
    expect(exported.books.single.chapters.first.favorite, isTrue);
    expect(exported.books.single.chapters.first.progress, .65);
    await helper.close();
    chapters = await helper.getUserArticles(library.id);
    expect(chapters.first.id, firstId);
    expect(chapters.first.favorite, isTrue);
    expect(chapters.first.readingProgress, .65);
    expect(chapters.first.lastOpened, greaterThan(0));
    final other = await helper.createUserLibrary('Restored');
    await helper.importUserBooks(other.id, exported.books);
    expect((await helper.getUserArticles(other.id)).first.readingProgress, .65);
    await helper.deleteUserLibrary(library.id);
    expect(await helper.getUserArticles(library.id), isEmpty);
    expect((await helper.getUserArticles(other.id)).length, 2);
  });

  test('failed multi-book import rolls back all inserted chapters', () async {
    final library = await helper.createUserLibrary('Atomic');
    await expectLater(
        helper.importUserBooks(library.id, [
          book,
          const ImportedBook(fingerprint: 'bad', title: 'Empty', chapters: [])
        ]),
        throwsArgumentError);
    expect(await helper.getUserArticles(library.id), isEmpty);
  });

  test('v8 migration preserves builtin state and metadata', () async {
    final db = await openDatabase('${temp.path}/reader.db', version: 8,
        onCreate: (db, _) async {
      await db.execute(
          'CREATE TABLE articles (id INTEGER PRIMARY KEY, title TEXT NOT NULL, author TEXT, source TEXT, year TEXT, text TEXT NOT NULL, url TEXT, cover_image TEXT, site TEXT NOT NULL, favorite INTEGER NOT NULL DEFAULT 0, reading_progress REAL NOT NULL DEFAULT 0, last_opened INTEGER NOT NULL DEFAULT 0)');
      await db.execute(
          'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      await db.insert('articles', {
        'id': 123,
        'title': 'Builtin',
        'text': 'body',
        'url': 'https://arcto.apoliteia.ru/article/123',
        'site': 'arcto',
        'favorite': 1,
        'reading_progress': .4,
        'last_opened': 900
      });
      await db.insert('meta', {'key': 'custom-setting', 'value': 'retained'});
    });
    await db.close();
    final library = await helper.createUserLibrary('New');
    await helper.importUserBooks(library.id, [book]);
    final builtin = await helper.getById(123);
    expect(builtin!.site, AppSite.arcto);
    expect(builtin.favorite, isTrue);
    expect(builtin.readingProgress, .4);
    expect(builtin.lastOpened, 900);
    expect(await helper.getMeta('custom-setting'), 'retained');
  });
  test('v10 retirement removes only old-library rows and their reading anchors',
      () async {
    final db = await helper.database;
    for (final (id, site, url) in [
      (90001, 'arcto', 'https://arcto.apoliteia.ru/a'),
      (90002, 'arcto_old', 'https://arctogaia.org.ru/a'),
      (90003, 'arcto', 'http://arctogaia.org.ru/legacy'),
      (90004, 'lenin', 'https://example.org/kept'),
    ]) {
      await db.insert('articles', {
        'id': id,
        'site': site,
        'url': url,
        'title': 'Stored article',
        'text': 'Original text',
        'favorite': 1,
        'reading_progress': .65,
        'last_opened': 1234
      });
      await helper.setMeta('reader_position_v1:$id', 'anchor');
    }
    await helper.setMeta('import_arcto_old', '2');
    await helper.setMeta('unrelated', 'preserved');
    final library = await helper.createUserLibrary('Personal');
    await helper.importUserBooks(library.id, [book]);
    final chapter = (await helper.getUserArticles(library.id)).first;
    await helper.setFavorite(chapter.id, true);
    await helper.saveReadingProgress(chapter.id, .82);
    await db.setVersion(10);
    await helper.close();
    expect(await helper.getById(90002), isNull);
    expect(await helper.getById(90003), isNull);
    for (final id in [90001, 90004]) {
      final kept = (await helper.getById(id))!;
      expect(kept.favorite, isTrue);
      expect(kept.readingProgress, .65);
      expect(kept.lastOpened, 1234);
      expect(kept.text, 'Original text');
      expect(await helper.getMeta('reader_position_v1:$id'), 'anchor');
    }
    expect(await helper.getMeta('reader_position_v1:90002'), isNull);
    expect(await helper.getMeta('reader_position_v1:90003'), isNull);
    expect(await helper.getMeta('import_arcto_old'), isNull);
    expect(await helper.getMeta('unrelated'), 'preserved');
    final retained = (await helper.getUserArticles(library.id)).first;
    expect(retained.favorite, isTrue);
    expect(retained.readingProgress, .82);
    expect(retained.text, chapter.text);
    await helper.close();
    expect(await helper.getById(90002), isNull);
    expect(
        (await helper.getUserArticles(library.id)).first.readingProgress, .82);
  });

  test('FB2 to database to ZIP to restored database retains text and state',
      () async {
    final parsed = BookImportService.parse('book.fb2',
        Uint8List.fromList(utf8.encode('''<?xml version="1.0" encoding="UTF-8"?>
<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0"><description><title-info><book-title>Original book</book-title><author><first-name>Alice</first-name><last-name>Writer</last-name></author></title-info></description><body><section><title><p>Z first</p></title><p>Original first paragraph.</p></section><section><title><p>A second</p></title><p>Original second paragraph.</p></section></body></FictionBook>''')));
    final library = await helper.createUserLibrary(parsed.name);
    await helper.importUserBooks(library.id, parsed.books);
    final original = await helper.getUserArticles(library.id);
    expect(original.length, 2);
    await helper.setFavorite(original.first.id, true);
    await helper.saveReadingProgress(original.first.id, .73);
    final exported = await helper.exportUserLibrary(library.id);
    final zip = BookImportService.exportZip(exported);
    final restoredPreview = BookImportService.parse('library.zip', zip);
    final restored = await helper.createUserLibrary('Restored');
    await helper.importUserBooks(restored.id, restoredPreview.books);
    await helper.close();
    final chapters = await helper.getUserArticles(restored.id);
    expect(chapters.map((c) => c.title), original.map((c) => c.title));
    expect(chapters.map((c) => c.text), original.map((c) => c.text));
    expect(chapters.first.favorite, true);
    expect(chapters.first.readingProgress, .73);
    expect(chapters.last.favorite, false);
    expect(chapters.last.readingProgress, 0);
    expect(await helper.importUserBooks(restored.id, restoredPreview.books), 0);
  });

  test(
      'builtin reimport retains user content, all reading state and unrelated metadata',
      () async {
    final db = await helper.database;
    await db.insert('articles', {
      'id': 123,
      'title': 'Old builtin',
      'text': 'old text',
      'site': 'arcto',
      'favorite': 1,
      'reading_progress': .42,
      'last_opened': 987
    });
    final library = await helper.createUserLibrary('Personal');
    await helper.importUserBooks(library.id, [book]);
    final chapter = (await helper.getUserArticles(library.id)).first;
    await helper.setFavorite(chapter.id, true);
    await helper.saveReadingProgress(chapter.id, .88);
    await helper.setMeta('reader-setting', 'preserved');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final key = utf8.decode(message!.buffer
          .asUint8List(message.offsetInBytes, message.lengthInBytes));
      final items = key == 'assets/articles.json.xz'
          ? [
              {
                'id': 123,
                'title': 'Updated builtin',
                'text': 'updated text',
                'site': 'arcto',
                'url': 'https://arcto.apoliteia.ru/article/123',
              },
              {
                'id': 124,
                'title': 'Modern builtin',
                'text': 'modern text',
                'site': 'arcto',
                'url': 'https://arcto.apoliteia.ru/article/124',
              }
            ]
          : key == 'assets/ft_articles.json.xz'
              ? [
                  {
                    'id': 1500007,
                    'title': 'Лекция 6',
                    'site': 'ft',
                    'text': 'merged lecture'
                  }
                ]
              : <Map<String, Object>>[];
      final compressed =
          XZEncoder().encodeBytes(utf8.encode(jsonEncode(items)));
      return ByteData.sublistView(compressed);
    });
    try {
      await helper.prepareSite(AppSite.arcto);
      expect((await helper.getAllArticles(AppSite.arcto)).map((a) => a.id),
          unorderedEquals([123, 124]));
      await helper.reimportFromAsset();
      expect((await helper.getAllArticles(AppSite.arcto)).map((a) => a.id),
          unorderedEquals([123, 124]));
      expect((await helper.getFavorites(AppSite.arcto)).single.id, 123);
      final merged = (await helper.getFavorites(AppSite.ft)).single;
      expect(merged.id, 1500007);
      expect(merged.readingProgress, closeTo(.42 * .6061657, .0001));
    } finally {
      messenger.setMockMessageHandler('flutter/assets', null);
    }
    await helper.close();
    final builtin = (await helper.getById(123))!;
    expect(builtin.text, 'updated text');
    expect(builtin.favorite, true);
    expect(builtin.readingProgress, .42);
    expect(builtin.lastOpened, 987);
    final retained = (await helper.getUserArticles(library.id)).first;
    expect(retained.id, chapter.id);
    expect(retained.text, chapter.text);
    expect(retained.favorite, true);
    expect(retained.readingProgress, .88);
    expect(await helper.getMeta('reader-setting'), 'preserved');
  });
}
