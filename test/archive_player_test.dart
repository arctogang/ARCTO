import 'package:arcto_reader_app/widgets/archive/archive_components.dart';
import 'package:arcto_reader_app/screens/archive_shell.dart';
import 'package:arcto_reader_app/theme/archive_theme.dart';
import 'package:arcto_reader_app/widgets/speech_playback.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Finder button(String text) =>
    find.byWidgetPredicate((w) => w is IconButton && w.tooltip == text);
void main() {
  test(
      'portraits use verified aliases and do not confuse relatives or surnames',
      () {
    expect(archivePortrait('Е. Головин'), isNotNull);
    expect(archivePortrait('А. Г. Дугин'), isNotNull);
    expect(archivePortrait('Дарья Дугина'), isNull);
    expect(archivePortrait('Екатерина Головина'), isNull);
    expect(archivePortrait('Анти-Дугин'), isNull);
    expect(archivePortrait('Неизвестный автор'), isNull);
  });
  testWidgets('player clamps seeks and shares pause state with mini player',
      (tester) async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SpeechPlayback.channel, (call) async {
      calls.add(call);
      return null;
    });
    final old = SpeechPlayback.status.value;
    addTearDown(() => SpeechPlayback.status.value = old);
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SpeechPlayback.channel, null));
    SpeechPlayback.status.value = {
      'id': 381,
      'state': 'paused',
      'title': 'Рембо и неоплатоническая традиция',
      'duration': 100000,
      'position': 120000
    };
    await tester.pumpWidget(MaterialApp(
        theme: archiveTheme(Brightness.dark),
        home: ArchivePlayer(onOpen: (_) {})));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).value, 100000);
    await tester.ensureVisible(button('Назад на 15 секунд'));
    await tester.pumpAndSettle();
    await tester.tap(button('Назад на 15 секунд'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'seek');
    expect(calls.last.arguments, {'position': 85000});
    await tester.tap(button('Вперёд на 15 секунд'));
    await tester.pumpAndSettle();
    expect(calls.last.arguments, {'position': 100000});
    await tester.tap(button('Продолжить'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'resume');
    SpeechPlayback.status.value = {
      ...SpeechPlayback.status.value,
      'state': 'playing',
      'position': 0
    };
    await tester.pumpAndSettle();
    expect(button('Пауза'), findsOneWidget);
    await tester.pumpWidget(MaterialApp(
        theme: archiveTheme(Brightness.dark),
        home: Scaffold(body: ArchiveMiniPlayer(onOpen: () {}))));
    await tester.pumpAndSettle();
    expect(button('Пауза'), findsOneWidget);
    await tester.tap(button('Пауза'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'pause');
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'unknown duration hides seek and does not invent time or progress',
      (tester) async {
    final old = SpeechPlayback.status.value;
    addTearDown(() => SpeechPlayback.status.value = old);
    SpeechPlayback.status.value = {
      'id': 381,
      'state': 'loading',
      'title': 'Озвучка'
    };
    await tester.pumpWidget(MaterialApp(
        theme: archiveTheme(Brightness.light),
        home: ArchivePlayer(onOpen: (_) {})));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
    expect(tester.widget<IconButton>(button('Назад на 15 секунд')).onPressed,
        isNull);
    expect(tester.widget<IconButton>(button('Продолжить')).onPressed, isNull);
    expect(find.text('Потоковая озвучка · длительность неизвестна'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
