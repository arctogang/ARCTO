import 'package:sqflite/sqflite.dart';
import '../models/ft_spans.dart';

const ftMigrationKey = 'ft_reading_v1';

// Run after the book import, including recovery after an interrupted import.
// The marker lives in the same transaction as the copy. Never edit Arctogaia.
Future<void> migrateFtReading(Transaction txn) async {
  if ((await txn.query('meta', where: 'key=?', whereArgs: [ftMigrationKey]))
      .isNotEmpty) {
    return;
  }
  await copyFtMarks(txn, ftSpans.keys);
  await txn.insert('meta', {'key': ftMigrationKey, 'value': '1'});
}

Future<void> copyFtMarks(Transaction txn, Iterable<int> ids) async {
  final oldIds = ids.where(ftSpans.containsKey).toSet();
  if (oldIds.isEmpty) return;
  final marks = List.filled(oldIds.length, '?').join(',');
  final oldRows = await txn.rawQuery(
      "SELECT id, favorite, reading_progress FROM articles WHERE site='arcto' AND (favorite=1 OR reading_progress>0) AND id IN ($marks)",
      oldIds.toList());
  for (final row in oldRows) {
    final span = ftSpans[row['id']]!;
    final p = (row['reading_progress'] as num).toDouble().clamp(0, 1);
    // An unstarted second half must not advance the first half.
    final position = p == 0
        ? 0.0
        : p == 1
            ? span.end
            : span.begin + p * (span.end - span.begin);
    final count = await txn.rawUpdate(
        "UPDATE articles SET favorite=MAX(favorite,?), reading_progress=MAX(reading_progress,?) WHERE site='ft' AND id=?",
        [row['favorite'], position, span.id]);
    if (count != 1) throw StateError('Не найдена лекция для переноса отметок');
  }
}
