import 'package:arcto_reader_app/models/article.dart';
import 'package:arcto_reader_app/models/article_sort.dart';
import 'package:arcto_reader_app/models/startup_shuffle.dart';
import 'package:arcto_reader_app/widgets/sort_button.dart';
import 'package:arcto_reader_app/widgets/startup_shuffle_setting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('startup setting defaults off and survives reopening', () async {
    String? stored;
    StartupShufflePreference create() => StartupShufflePreference(
          read: () async => stored,
          write: (v) async => stored = v ? '1' : '0',
        );
    final first = create();
    await first.load();
    expect(first.value, isFalse);
    await first.select(true);
    final reopened = create();
    await reopened.load();
    expect(reopened.value, isTrue);
    await reopened.select(false);
    await first.load();
    expect(first.value, isFalse);
    first.dispose();
    reopened.dispose();
  });

  test('read failure defaults off and write failure keeps saved preference',
      () async {
    final failedRead = StartupShufflePreference(
      read: () async => throw StateError('read'),
      write: (_) async {},
    );
    await failedRead.load();
    expect(failedRead.value, isFalse);
    final failedWrite = StartupShufflePreference(
      read: () async => '1',
      write: (_) async => throw StateError('disk'),
    );
    await failedWrite.load();
    await expectLater(failedWrite.select(false), throwsStateError);
    expect(failedWrite.value, isTrue);
    failedRead.dispose();
    failedWrite.dispose();
  });

  test('shuffle keeps rows, state and filtered order stable for one session',
      () {
    final rows = List.generate(
        30,
        (i) => Article(
              id: i - 10,
              title: 'Статья $i',
              author: '',
              source: '',
              year: '',
              text: '',
              url: '',
              favorite: i.isEven,
              readingProgress: i / 30,
            ));
    final ids = rows.map((r) => r.id).toList();
    final first = StartupShuffle.arrange(rows, seed: 5);
    final second = StartupShuffle.arrange(rows.reversed.toList(), seed: 5);
    expect(first.map((r) => r.id), second.map((r) => r.id));
    expect(rows.map((r) => r.id), ids);
    expect(first.toSet(), rows.toSet());
    final filtered =
        StartupShuffle.arrange(rows.where((r) => r.favorite).toList(), seed: 5);
    expect(filtered.map((r) => r.id),
        first.where((r) => r.favorite).map((r) => r.id));
    expect(StartupShuffle.arrange(rows, seed: 6).map((r) => r.id).toList(),
        isNot(first.map((r) => r.id).toList()));
  });

  testWidgets(
      'manual standard order overrides startup shuffle for this session',
      (tester) async {
    final previous = StartupShuffle.active.value;
    final saved = StartupShuffle.preference.value;
    final order = SortController.order.value;
    addTearDown(() {
      StartupShuffle.active.value = previous;
      StartupShuffle.preference.value = saved;
      SortController.order.value = order;
    });
    StartupShuffle.preference.value = true;
    StartupShuffle.active.value = true;
    SortController.order.value = ArticleSort.standard;
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SortButton(libraryFeed: true))));
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Как в библиотеке'));
    await tester.pumpAndSettle();
    expect(StartupShuffle.active.value, isFalse);
    expect(StartupShuffle.preference.value, isTrue);
  });

  testWidgets('setting changes only after storage succeeds', (tester) async {
    final previous = StartupShuffle.active.value;
    addTearDown(() => StartupShuffle.active.value = previous);
    var fail = false;
    final preference = StartupShufflePreference(
      read: () async => null,
      write: (_) async {
        if (fail) throw StateError('disk');
      },
    );
    addTearDown(preference.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: StartupShuffleSetting(preference: preference))));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(preference.value, isTrue);
    expect(StartupShuffle.active.value, isTrue);
    fail = true;
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(preference.value, isTrue);
    expect(StartupShuffle.active.value, isTrue);
    expect(find.text('Не удалось сохранить настройку запуска'), findsOneWidget);
  });
}
