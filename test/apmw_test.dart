import 'dart:io';
import 'dart:ui' as ui;
import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/models/foreign_agent_notice.dart';
import 'package:arcto_reader_app/services/reading_backup.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const site = AppSite.apmw;
  late DatabaseHelper db;
  late Directory path;
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    path = await Directory.systemTemp.createTemp('apmw_');
    db = DatabaseHelper.forTesting('${path.path}/reader.db');
  });
  tearDownAll(() async {
    await db.close();
    await path.delete(recursive: true);
  });

  test('conference loads lazily and keeps both volumes in print order',
      () async {
    expect(await db.countArticles(site), 87);
    final sql = await db.database;
    expect(await sql.query('articles', where: "site='apmw'"), isEmpty);
    await db.prepareSite(AppSite.arcto);
    await db.setFavorite(831, true);
    await db.saveReadingProgress(831, .7);
    final before = await db.getById(831);
    final items = await db.getAllArticles(site);
    expect(items, hasLength(87));
    expect(items.map((a) => a.id).toSet(), hasLength(87));
    expect(items.first.id, 1400000);
    expect(items.every((a) => a.site == site), isTrue);
    expect(
        items.where((a) => a.title.startsWith('Вводные тезисы')), hasLength(6));
    expect(items.where((a) => a.year.contains('№ 3')), hasLength(48));
    expect(items.where((a) => a.year.contains('№ 4')), hasLength(38));
    expect((await db.getSources(site)).map((s) => s.split('.').first), [
      'О конференции',
      'Открытие',
      'I',
      'II',
      'III',
      'IV',
      'V',
      'VI',
      'Закрытие',
      'Об авторах'
    ]);
    expect((await db.getById(831))!.toMap(), before!.toMap());
    expect((await db.getById(1403294))!.author, 'Антон Александров');
    expect((await db.getById(1403452))!.author, 'Валерий Коровин');
    expect((await db.getById(1403459))!.author, 'Александр Кузнецов');
    expect((await db.getById(1404040))!.author, 'Натэлла Сперанская');
    expect((await db.getById(1404177))!.author, 'Светлана Кардинская');
  });

  test('published languages, search and cross-page article breaks', () async {
    final stats = await db.getAuthorStats(site);
    expect(stats['Александр Дугин']!.count, 8);
    expect(stats['Клаудио Мутти']!.count, 4);
    expect(stats.containsKey('Claudio Mutti'), isFalse);
    expect((await db.getByAuthor(site, 'Yuri Mamlyev')).length, 2);
    expect((await db.search(site, 'Дьяволополис')).any((a) => a.id == 1403013),
        isTrue);
    final en = await db.getById(1403059);
    final ru = await db.getById(1403070);
    expect(en!.text, contains('(31)'));
    expect(en.text, isNot(contains('Клаудио Мутти')));
    expect(ru!.text, contains('Доктрина Единства'));
    expect(ru.text, isNot(contains('Martian Capella')));
    expect(ForeignAgentNotices.mentions((await db.getById(1403100))!),
        hasLength(1));
    expect(ForeignAgentNotices.mentions((await db.getById(1404254))!), isEmpty);
  });

  test('all illustration assets decode offline and all texts open', () async {
    final images = <String>{'assets/images/apmw/3-7-0.webp'};
    for (final item in await db.getAllArticles(site)) {
      final a = (await db.getById(item.id))!;
      expect(a.text.length, greaterThan(150));
      expect(a.text, isNot(contains('\ufffd')));
      for (final match
          in RegExp(r'^\[img:(.+)\]$', multiLine: true).allMatches(a.text)) {
        images.add(match[1]!);
      }
    }
    expect(images, hasLength(104));
    for (final image in images) {
      final data = await rootBundle.load(image);
      final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          targetWidth: 80);
      final frame = await codec.getNextFrame();
      expect(frame.image.height, greaterThan(0));
      frame.image.dispose();
      codec.dispose();
    }
  });

  test(
      'marks survive restart, asset reload and offline restore on a fresh install',
      () async {
    await db.prepareSite(site);
    await db.setFavorite(1404015, true);
    await db.saveReadingProgress(1404015, .46);
    await (await db.database).delete('meta', where: "key='import_apmw'");
    await db.close();
    await db.prepareSite(site);
    final a = (await db.getById(1404015))!;
    expect(a.readingProgress, .46);
    expect(a.favorite, isTrue);
    final backup =
        ReadingBackup.decode((await ReadingBackup.collect(db)).encode());
    final fresh = DatabaseHelper.forTesting('${path.path}/restore.db');
    try {
      expect((await backup.restore(fresh)).skipped, 0);
      expect((await fresh.getById(1404015))!.favorite, isTrue);
      expect((await fresh.getById(1404015))!.readingProgress, .46);
    } finally {
      await fresh.close();
    }
  });
}
