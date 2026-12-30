import 'dart:math';

import 'package:flutter/foundation.dart';

import '../db/database_helper.dart';
import 'article.dart';

class StartupShufflePreference extends ValueNotifier<bool> {
  final Future<String?> Function() read;
  final Future<void> Function(bool) write;

  StartupShufflePreference({required this.read, required this.write})
      : super(false);

  Future<void> load() async {
    try {
      value = await read() == '1';
    } catch (_) {
      value = false;
    }
  }

  Future<void> select(bool enabled) async {
    await write(enabled);
    value = enabled;
  }
}

class StartupShuffle {
  StartupShuffle._();

  static final preference = StartupShufflePreference(
    read: () => DatabaseHelper.instance.getMeta('random_articles_on_start'),
    write: (enabled) => DatabaseHelper.instance
        .setMeta('random_articles_on_start', enabled ? '1' : '0'),
  );
  static final active = ValueNotifier(false);
  // Generated once per application process, not on page rebuild or resume.
  static final int sessionSeed = Random().nextInt(0x7fffffff);

  static List<Article> arrange(List<Article> articles, {int? seed}) {
    final actualSeed = seed ?? sessionSeed;
    final ranks = {
      for (final article in articles)
        article.id: Random(actualSeed ^ article.id).nextDouble(),
    };
    return List<Article>.of(articles)
      ..sort((a, b) {
        final result = ranks[a.id]!.compareTo(ranks[b.id]!);
        return result == 0 ? a.id.compareTo(b.id) : result;
      });
  }
}
