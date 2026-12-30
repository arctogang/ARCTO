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
  const site = AppSite.ft;
  late DatabaseHelper db;
  late Directory path;
  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    path = await Directory.systemTemp.createTemp('ft_');
    db = DatabaseHelper.forTesting('${path.path}/reader.db');
  });
  tearDown(() async {
    await db.close();
    await path.delete(recursive: true);
  });

  test('all illustration assets decode offline and all texts open', () async {
    final images = <String>{'assets/images/ft/cover.jpg'};
    for (final item in await db.getAllArticles(site)) {
      final a = (await db.getById(item.id))!;
      expect(a.text.length, greaterThan(150));
      expect(a.text, isNot(contains('\ufffd')));
      for (final match
          in RegExp(r'^\[img:(.+)\]$', multiLine: true).allMatches(a.text)) {
        images.add(match[1]!);
      }
    }
    expect(images, hasLength(22));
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

  test('15 full lectures, printed sections, gaps and notices', () async {
    expect(await db.countArticles(site), 19);
    final items = await db.getAllArticles(site);
    expect(items.map((a) => a.id), List.generate(19, (i) => 1500000 + i));
    expect(await db.getSources(site), ['Введение', 'Лекции', 'Приложения']);
    final lectures = await db.getBySource(site, 'Лекции');
    expect(lectures, hasLength(15));
    for (var i = 0; i < 15; i++) {
      expect(lectures[i].title, startsWith('Лекция ${i + 1}.'));
      final a = (await db.getById(lectures[i].id))!;
      expect(a.text.length, greaterThan(30000));
      expect(a.text, isNot(contains('Web Archive')));
    }
    expect((await db.search(site, 'Идея прочитать подобную лекцию')).single.id,
        1500004);
    expect(
        (await db.search(site, 'излечивало этот разрыв')).single.id, 1500013);
    expect(ForeignAgentNotices.mentions((await db.getById(1500009))!),
        hasLength(1));
  });

  test('merge marks by text interval only once without touching archive',
      () async {
    await db.prepareSite(AppSite.arcto);
    await db.setFavorite(112, true);
    await db.saveReadingProgress(112, .25);
    await db.setFavorite(118, true);
    await db.saveReadingProgress(118, 1);
    await db.saveReadingProgress(115, .5);
    await db.setFavorite(114, true);
    await db.saveReadingProgress(113, .4);
    await db.saveReadingProgress(151, 1);
    await db.saveReadingProgress(163, 1);
    final old = (await db.getById(118))!.toMap();
    await Future.wait([db.prepareSite(site), db.prepareSite(site)]);
    expect((await db.getById(1500001))!.favorite, isTrue);
    expect((await db.getById(1500001))!.readingProgress, .25);
    expect(
        (await db.getById(1500002))!.readingProgress, closeTo(.24945, .0001));
    expect((await db.getById(1500002))!.favorite, isTrue);
    expect((await db.getById(1500003))!.favorite, isTrue);
    expect(
        (await db.getById(1500003))!.readingProgress, closeTo(.86978, .0001));
    expect(
        (await db.getById(1500013))!.readingProgress, closeTo(.60836, .0001));
    expect((await db.getById(1500016))!.readingProgress, 1);
    await db.setFavorite(1500003, false);
    await (await db.database).delete('meta', where: "key='import_ft'");
    await db.close();
    await db.prepareSite(site);
    expect((await db.getById(1500003))!.favorite, isFalse);
    expect(
        (await db.getById(1500003))!.readingProgress, closeTo(.86978, .0001));
    expect((await db.getById(118))!.toMap(), old);
  });

  test('old backup after opening FT and independent new backup round trip',
      () async {
    await db.prepareSite(AppSite.arcto);
    await db.setFavorite(152, true);
    await db.saveReadingProgress(152, .5);
    final old =
        ReadingBackup.decode((await ReadingBackup.collect(db)).encode());
    final other = DatabaseHelper.forTesting('${path.path}/other.db');
    final fresh = DatabaseHelper.forTesting('${path.path}/fresh.db');
    try {
      await other.prepareSite(site);
      expect((await old.restore(other)).changed, 1);
      expect((await other.getById(1500013))!.favorite, isTrue);
      expect((await other.getById(1500013))!.readingProgress,
          closeTo(.83249, .0001));
      await other.setFavorite(1500013, false);
      expect((await old.restore(other)).changed, 0);
      expect((await other.getById(1500013))!.favorite, isFalse);
      final current =
          ReadingBackup.decode((await ReadingBackup.collect(other)).encode());
      expect((await current.restore(fresh)).skipped, 0);
      expect((await fresh.getById(152))!.favorite, isTrue);
      expect((await fresh.getById(1500013))!.favorite, isFalse);
      expect((await fresh.getById(1500013))!.readingProgress,
          closeTo(.83249, .0001));
    } finally {
      await other.close();
      await fresh.close();
    }
  });
}
