import 'dart:async';

import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/widgets/playback_speed_sheet.dart';
import 'package:arcto_reader_app/widgets/speech_playback.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final recording = <Object?, Object?>{
    'id': 381,
    'state': 'paused',
    'recording': true,
    'duration': 120000,
    'speed': 1.25,
  };

  Future<void> open(WidgetTester tester,
      {double initial = 1,
      required Future<void> Function(double) onChanged,
      ThemeData? theme,
      bool reducedMotion = false,
      double textScale = 1}) async {
    await tester.pumpWidget(MaterialApp(
        theme: theme,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                disableAnimations: reducedMotion,
                textScaler: TextScaler.linear(textScale)),
            child: child!),
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => showPlaybackSpeedSheet(context,
                        initialValue: initial, onChanged: onChanged),
                    child: const Text('Скорость'))))));
    await tester.tap(find.text('Скорость'));
    await tester.pumpAndSettle();
  }

  testWidgets('presets, stepper and reset apply exact speeds', (tester) async {
    final applied = <double>[];
    await open(tester, onChanged: (v) async => applied.add(v));
    await tester.tap(find.byKey(const ValueKey('speed-1.5')));
    await tester.pumpAndSettle();
    expect(applied, [1.5]);
    await tester.tap(find.byTooltip('Быстрее на 0,05'));
    await tester.pumpAndSettle();
    expect(applied.last, 1.55);
    await tester.tap(find.byKey(const ValueKey('speed-1.0')));
    await tester.pumpAndSettle();
    expect(applied.last, 1);
    expect(
        tester.widget<Text>(find.byKey(const ValueKey('speed-readout'))).data,
        '1×');
  });

  testWidgets('ruler follows drag and commits once at release', (tester) async {
    final applied = <double>[];
    await open(tester, onChanged: (v) async => applied.add(v));
    final slider = find.byKey(const ValueKey('speed-ruler'));
    final gesture = await tester.startGesture(tester.getCenter(slider));
    await gesture.moveBy(const Offset(110, 0));
    await tester.pump();
    expect(tester.widget<Slider>(slider).value, greaterThan(1));
    expect(applied, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(applied, hasLength(1));
    expect(applied.single, inInclusiveRange(.5, 2));
    expect((applied.single * 20).round(), closeTo(applied.single * 20, .001));
  });

  testWidgets('ruler supports keyboard steps and upper bound', (tester) async {
    final applied = <double>[];
    await open(tester, onChanged: (v) async => applied.add(v));
    await tester.tap(find.byKey(const ValueKey('speed-ruler')));
    await tester.pumpAndSettle();
    final before = tester.widget<Slider>(find.byType(Slider)).value;
    tester.widget<Slider>(find.byType(Slider)).focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).value,
        closeTo(before + .05, .001));
    expect(applied.last, closeTo(before + .05, .001));
    await tester.tap(find.byKey(const ValueKey('speed-2.0')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<IconButton>(find.byWidgetPredicate(
                (w) => w is IconButton && w.tooltip == 'Быстрее на 0,05'))
            .onPressed,
        isNull);
  });

  testWidgets('stepper respects bounds and failed change restores prior value',
      (tester) async {
    await open(tester,
        initial: .5,
        onChanged: (_) async => throw PlatformException(code: 'unavailable'));
    expect(
        tester
            .widget<IconButton>(find.byWidgetPredicate(
                (w) => w is IconButton && w.tooltip == 'Медленнее на 0,05'))
            .onPressed,
        isNull);
    await tester.tap(find.byKey(const ValueKey('speed-2.0')));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).value, .5);
    expect(find.textContaining('Не удалось изменить скорость'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending change blocks duplicate requests', (tester) async {
    final pending = Completer<void>();
    final applied = <double>[];
    await open(tester, onChanged: (v) {
      applied.add(v);
      return pending.future;
    });
    await tester.tap(find.byKey(const ValueKey('speed-1.5')));
    await tester.pump();
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    expect(
        tester
            .widget<ChoiceChip>(find.byKey(const ValueKey('speed-2.0')))
            .onSelected,
        isNull);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    pending.complete();
    await tester.pumpAndSettle();
    expect(applied, [1.5]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('close, outside tap and back do not alter speed', (tester) async {
    final applied = <double>[];
    await open(tester, initial: 1.25, onChanged: (v) async => applied.add(v));
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Скорость'));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1.25);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Скорость'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PlaybackSpeedSheet), findsNothing);
    expect(applied, isEmpty);
  });

  testWidgets('button binds the current article and native speed command',
      (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SpeechPlayback.channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(SpeechPlayback.channel, null));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SpeechSpeedButton(status: recording))));
    await tester.tap(find.text('1.25×'));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1.25);
    await tester.tap(find.byKey(const ValueKey('speed-1.5')));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'setSpeed');
    expect(calls.single.arguments, {'speed': 1.5, 'id': 381});
  });

  testWidgets(
      'streaming, saving, loading and unavailable native speed stay hidden',
      (tester) async {
    for (final overrides in [
      {'recording': false},
      {'state': 'saving'},
      {'state': 'loading'},
      {'state': 'idle'},
      {'duration': 0},
      {'speedAvailable': false},
    ]) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SpeechSpeedButton(status: {...recording, ...overrides}))));
      expect(find.byType(TextButton), findsNothing);
    }
  });

  testWidgets('large text and reduced motion work in both classic themes',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final theme in [
      lightThemeFor(AppSite.arcto),
      darkThemeFor(AppSite.arcto)
    ]) {
      await open(tester,
          theme: theme,
          textScale: 2,
          reducedMotion: true,
          onChanged: (_) async {});
      await tester.ensureVisible(find.byKey(const ValueKey('speed-1.5')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('speed-1.5')));
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1.5);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
