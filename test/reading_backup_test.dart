import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/models/author_names.dart';
import 'package:arcto_reader_app/services/book_import_service.dart';
import 'package:arcto_reader_app/services/reading_backup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late DatabaseHelper from, to;
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('arcto_marks_');
    from = DatabaseHelper.forTesting('${dir.path}/old.db');
    to = DatabaseHelper.forTesting('${dir.path}/new.db');
  });
  tearDown(() async {
    await from.close();
    await to.close();
    await dir.delete(recursive: true);
  });

  test(
      'built-in marks load an unopened library, merge, repeat and survive restart',
      () async {
    await from.prepareSite(AppSite.arcto);
    await from.setFavorite(831, true);
    await from.saveReadingProgress(1044, .63);
    final backup = await ReadingBackup.collect(from);
    expect(backup.favorites, 1);
    expect(backup.started, 1);
    expect(backup.count, 2);
    final file =
        await File('${dir.path}/backup.json').writeAsBytes(backup.encode());
    final copy = ReadingBackup.decode(await file.readAsBytes());
    expect((await copy.restore(to)).changed, 2);
    expect(to.changes.value, 1);
    await to.saveReadingProgress(1044, .91);
    await to.setFavorite(1044, true);
    await to.saveReadingProgress(831, .23);
    final before = to.changes.value;
    expect((await copy.restore(to)).unchanged, 2);
    expect(to.changes.value, before);
    await to.close();
    expect((await to.getById(1044))!.readingProgress, .91);
    expect((await to.getById(1044))!.favorite, isTrue);
    expect((await to.getById(831))!.favorite, isTrue);
    expect((await to.getById(831))!.readingProgress, .23);
    expect((await to.getById(831))!.text, (await from.getById(831))!.text);
  });

  test(
      'ZIP chapter identity survives new IDs, missing and ambiguous matches are skipped',
      () async {
    const fb2 =
        '<FictionBook><description><title-info><book-title>Книга</book-title></title-info></description>'
        '<body><section><title><p>А</p></title><p>Первая глава</p></section>'
        '<section><title><p>Б</p></title><p>Вторая глава</p></section></body></FictionBook>';
    final lib = await from.createUserLibrary('Полка');
    await from.importUserBooks(
        lib.id, BookImportService.parse('a.fb2', utf8.encode(fb2)).books);
    final zip =
        BookImportService.exportZip(await from.exportUserLibrary(lib.id));
    await from.setFavorite(-2, true);
    await from.saveReadingProgress(-2, .77);
    final bytes = (await ReadingBackup.collect(from)).encode();
    expect(utf8.decode(bytes), isNot(contains('Вторая глава')));
    final backup = ReadingBackup.decode(bytes);
    final other = await to.createUserLibrary('Другая');
    final different = BookImportService.parse(
        'b.fb2', utf8.encode(fb2.replaceAll('Вторая глава', 'Другой текст')));
    await to.importUserBooks(other.id, different.books);
    expect((await backup.restore(to)).skipped, 1);
    final restored = BookImportService.parse('copy.zip', zip);
    final target = await to.createUserLibrary(restored.name);
    await to.importUserBooks(target.id, restored.books);
    expect((await backup.restore(to)).changed, 1);
    await to.close();
    expect((await to.getById(-2))!.favorite, isFalse);
    expect((await to.getById(-3))!.readingProgress, 0);
    expect((await to.getById(-4))!.readingProgress, .77);
    expect((await to.getById(-4))!.favorite, isTrue);
    final duplicate = await to.createUserLibrary(restored.name);
    await to.importUserBooks(duplicate.id, restored.books);
    expect((await backup.restore(to)).skipped, 1);
    expect((await to.getById(-6))!.favorite, isFalse);
  });

  test('invalid format, version, values, oversize and duplicates rejected', () {
    final row = {'site': 'arcto', 'id': 831, 'favorite': true, 'progress': .85};
    for (final value in [
      null,
      {},
      {
        'format': 'arcto.reading',
        'version': 2,
        'items': [row]
      },
      for (final broken in [
        row,
        {...row, 'progress': -1},
        {...row, 'favorite': 1},
        {...row, 'site': 'user'},
        null
      ])
        {
          'format': 'arcto.reading',
          'version': 1,
          'items': [row, broken]
        }
    ]) {
      expect(() => ReadingBackup.decode(utf8.encode(jsonEncode(value))),
          throwsFormatException);
    }
    expect(() => ReadingBackup.decode(Uint8List(ReadingBackup.maxBytes + 1)),
        throwsFormatException);
    expect(
        () => ReadingBackup.decode(utf8.encode('{bad')), throwsFormatException);
  });

  test('unknown library and wrong site never fall back to Arcto', () async {
    await to.prepareSite(AppSite.arcto);
    final copy = ReadingBackup.decode(utf8.encode(jsonEncode({
      'format': 'arcto.reading',
      'version': 1,
      'items': [
        for (final key in ['unknown', 'dugin_4pt'])
          {'site': key, 'id': 831, 'favorite': true, 'progress': .55}
      ]
    })));
    expect((await copy.restore(to)).skipped, 2);
    expect((await to.getById(831))!.favorite, isFalse);
  });

  test('directory counts every original byline and weights progress by article',
      () async {
    const site = AppSite.arcto;
    final articles = await from.getByAuthor(site, 'А.Г. Дугин');
    expect(articles, hasLength(529));
    expect(articles.map((a) => a.id).toSet(), hasLength(529));
    expect(articles.map((a) => a.author).toSet(), hasLength(5));
    await from.saveReadingProgress(
        articles.firstWhere((a) => a.author == 'A.Дугин').id, 1);
    final stats = await from.getAuthorStats(site);
    expect(stats['Александр Дугин']!.progress, closeTo(1 / 529, .0000001));
    expect(stats['Евгений Головин']!.count, 11);
    expect(stats['Клаудио Мутти']!.count, 2);
    expect(stats['Юлиус Эвола']!.count, 3);
    expect((await from.getByAuthor(site, 'Ю. Эвола')).length, 3);
    expect(stats.containsKey('Ю. Эвола'), isFalse);
    expect(AuthorNames.display('Екатерина Головина'), 'Екатерина Головина');
    expect(AuthorNames.display('Даша Дугина'), 'Дарья Дугина');
    expect(AuthorNames.display('Анти-Дугин'), 'Анти-Дугин');
    expect(AuthorNames.display('Редактура Александра Дугина'),
        'Редактура Александра Дугина');
    expect(
        AuthorNames.display('А. Дугин и Е. Головин'), 'А. Дугин и Е. Головин');
  });
  test('multi-batch import rolls back on failure, then restores all 710 marks',
      () async {
    await to.prepareSite(AppSite.arcto);
    final db = await to.database;
    final rows = await db
        .rawQuery("SELECT id FROM articles WHERE site='arcto' ORDER BY id");
    expect(rows.length, 710);
    final backup = ReadingBackup.decode(utf8.encode(jsonEncode({
      'format': 'arcto.reading',
      'version': 1,
      'items': [
        for (final row in rows)
          {'site': 'arcto', 'id': row['id'], 'favorite': true, 'progress': .6}
      ]
    })));
    await db.execute(
        "CREATE TRIGGER stop_import BEFORE UPDATE OF favorite ON articles "
        "WHEN OLD.id=(SELECT MAX(id) FROM articles) BEGIN SELECT RAISE(ABORT,'test failure'); END");
    await expectLater(backup.restore(to), throwsA(isA<DatabaseException>()));
    expect((await ReadingBackup.collect(to)).count, 0);
    expect(to.changes.value, 0);
    await db.execute('DROP TRIGGER stop_import');
    expect((await backup.restore(to)).changed, 710);
    expect((await ReadingBackup.collect(to)).started, 710);
    expect((await backup.restore(to)).unchanged, 710);
  });
}
