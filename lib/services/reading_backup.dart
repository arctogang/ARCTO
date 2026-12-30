import 'dart:convert';
import 'dart:typed_data';

import '../db/database_helper.dart';
import '../db/ft_reading.dart';
import '../models/app_site.dart';

typedef _Row = Map<String, Object?>;
typedef RestoreResult = ({int changed, int skipped, int unchanged});

/// Only reading marks are portable here. Book text is carried by library ZIPs.
class ReadingBackup {
  static const maxBytes = 16 * 1024 * 1024;
  static const _format = 'arcto.reading';
  static const _invalid = FormatException(
      'Выберите файл избранного и прогресса Arcto в формате JSON.');
  static const tooLarge = FormatException('Размер файла превышает 16 МБ.');
  static const _projection = '''
    SELECT a.id, a.site, a.favorite, a.reading_progress,
           b.fingerprint, c.position, u.id AS libraryId, u.name AS library
    FROM articles a
    LEFT JOIN library_chapters c ON c.article_id=a.id
    LEFT JOIN library_books b ON c.book_id=b.id
    LEFT JOIN user_libraries u ON u.id=b.library_id
  ''';

  final List<_Row> _items;
  final bool _independentFt;
  ReadingBackup._(this._items, this._independentFt);

  int get count => _items.length;
  int get favorites => _items.where((e) => e['favorite'] == true).length;
  int get started => _items.where((e) => (e['progress'] as num) > 0).length;
  bool get hasBooks => _items.any((e) => e['site'] == 'user');

  static Future<ReadingBackup> collect(DatabaseHelper helper) async {
    final db = await helper.database;
    final rows = await db.rawQuery(
        '$_projection WHERE a.favorite=1 OR a.reading_progress>0 ORDER BY a.id');
    return ReadingBackup._([
      for (final row in rows)
        {
          'site': row['site'],
          if (row['site'] == 'user') ...{
            'libraryId': row['libraryId'],
            'library': row['library'],
            'fingerprint': row['fingerprint'],
            'position': row['position'],
          } else
            'id': row['id'],
          'favorite': row['favorite'] == 1,
          'progress': row['reading_progress'],
        }
    ], await helper.getMeta(ftMigrationKey) != null);
  }

  Uint8List encode() {
    final bytes = utf8.encode(jsonEncode({
      'format': _format,
      'version': 1,
      if (_independentFt) 'independentFt': true,
      'items': _items
    }));
    if (bytes.length > maxBytes) throw tooLarge;
    return bytes;
  }

  static ReadingBackup decode(Uint8List bytes) {
    if (bytes.length > maxBytes) throw tooLarge;
    final Object? data;
    try {
      data = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw _invalid;
    }
    if (data is! _Row || data['format'] != _format || data['items'] is! List) {
      throw _invalid;
    }
    if (data['version'] != 1) {
      throw const FormatException(
          'Эта версия файла не поддерживается. Обновите Arcto.');
    }
    final items = <_Row>[];
    final seen = <Object>{};
    for (final item in data['items'] as List) {
      if (item is! _Row ||
          item['site'] is! String ||
          item['favorite'] is! bool) {
        throw _invalid;
      }
      final progress = item['progress'];
      if (progress is! num ||
          !progress.isFinite ||
          progress < 0 ||
          progress > 1) {
        throw _invalid;
      }
      if (item['site'] == 'user') {
        for (final key in ['fingerprint', 'library', 'libraryId']) {
          final value = item[key];
          if (value is! String || value.isEmpty) throw _invalid;
        }
        final pos = item['position'];
        if (pos is! int ||
            pos < 0 ||
            !seen.add((item['libraryId'], item['fingerprint'], pos))) {
          throw _invalid;
        }
      } else if (item['id'] is! int || !seen.add((item['site'], item['id']))) {
        throw _invalid;
      }
      items.add(item);
    }
    return ReadingBackup._(items, data['independentFt'] == true);
  }

  Future<RestoreResult> restore(DatabaseHelper helper) async {
    // A fresh install has no rows yet for sites that were never opened.
    final sites = _items.map((e) => e['site']).toSet();
    for (final site in AppSite.values) {
      if (sites.contains(site.key) || (site == AppSite.ft && _independentFt)) {
        await helper.prepareSite(site);
      }
    }
    final db = await helper.database;
    final result = await db.transaction((txn) async {
      final builtIn = <(String, int), _Row>{};
      final chapters = <(String, int), List<_Row>>{};
      final keys = [
        for (final site in AppSite.values)
          if (sites.contains(site.key)) site.key,
        if (sites.contains('user')) 'user'
      ];
      if (keys.isNotEmpty) {
        final marks = List.filled(keys.length, '?').join(',');
        for (final row in await txn.rawQuery(
            '$_projection WHERE a.site IN ($marks)', keys)) {
          if (row['site'] == 'user') {
            if (row['fingerprint'] == null) continue;
            final key = (row['fingerprint'] as String, row['position'] as int);
            (chapters[key] ??= []).add(row);
          } else {
            builtIn[(row['site'] as String, row['id'] as int)] = row;
          }
        }
      }

      _Row? resolve(_Row item) {
        if (item['site'] != 'user') return builtIn[(item['site'], item['id'])];
        // Negative article IDs are assigned anew on each device. An exact
        // library ID wins, otherwise require an unambiguous library name.
        final matches = chapters[(item['fingerprint'], item['position'])];
        if (matches == null) return null;
        final local = matches
            .where((r) => r['libraryId'] == item['libraryId'])
            .firstOrNull;
        if (local != null) return local;
        return matches
            .where((r) => r['library'] == item['library'])
            .singleOrNull;
      }

      final pending = <int, (_Row, _Row)>{};
      final conflicts = <int>{};
      for (final item in _items) {
        final row = resolve(item);
        if (row == null) continue;
        final id = row['id'] as int;
        if (pending.containsKey(id)) conflicts.add(id);
        pending[id] = (row, item);
      }
      pending.removeWhere((id, _) => conflicts.contains(id));
      final oldBookIds = <int>[];
      var changed = 0;
      var batch = txn.batch();
      for (final (row, item) in pending.values) {
        final favorite = item['favorite'] == true ? 1 : 0;
        final progress = item['progress'] as num;
        if (favorite <= (row['favorite'] as int) &&
            progress <= (row['reading_progress'] as num)) {
          continue;
        }
        batch.rawUpdate(
            'UPDATE articles SET favorite=MAX(favorite,?), reading_progress=MAX(reading_progress,?) WHERE id=?',
            [favorite, progress, row['id']]);
        if (row['site'] == 'arcto') oldBookIds.add(row['id'] as int);
        changed++;
        if (changed % 500 == 0) {
          await batch.commit(noResult: true);
          batch = txn.batch();
        }
      }
      if (changed % 500 != 0) await batch.commit(noResult: true);
      // A pre-book backup can also be imported after opening the new library.
      if (!_independentFt &&
          !sites.contains('ft') &&
          oldBookIds.isNotEmpty &&
          (await txn.query('meta', where: 'key=?', whereArgs: [ftMigrationKey]))
              .isNotEmpty) {
        await copyFtMarks(txn, oldBookIds);
      }
      return (
        changed: changed,
        skipped: count - pending.length,
        unchanged: pending.length - changed
      );
    });
    if (result.changed > 0) helper.notifyUserStateChanged();
    return result;
  }
}
