import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/app_site.dart';

/// «Четвертая политическая теория» скрыта из списка сайтов и появляется
/// случайно: раз в 3–5 запусков приложения.
Future<void> rollRareSite() async {
  try {
    final file = File(p.join(await getDatabasesPath(), 'rare_site_countdown'));
    final random = Random();
    var left = int.tryParse(
          file.existsSync() ? file.readAsStringSync().trim() : '',
        ) ??
        3 + random.nextInt(3);
    left -= 1;
    final visible = left <= 0;
    if (visible) left = 3 + random.nextInt(3);
    await file.parent.create(recursive: true);
    await file.writeAsString('$left');
    SiteController.rareVisible.value = visible;
  } catch (_) {
    SiteController.rareVisible.value = false;
  }
}
