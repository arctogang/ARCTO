import 'dart:math';

import 'package:arcto_reader_app/widgets/sort_button.dart';
import 'package:arcto_reader_app/widgets/splash_credits.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Draw implements Random {
  final int value;
  _Draw(this.value);
  @override
  int nextInt(int max) {
    expect(max, 10000);
    return value;
  }

  @override
  bool nextBool() => throw UnimplementedError();
  @override
  double nextDouble() => throw UnimplementedError();
}

void main() {
  test('rare producer occupies exactly one of 10000 equally likely draws', () {
    final credits = [
      for (var i = 0; i < 10000; i++) chooseProducerCredit(_Draw(i))
    ];
    expect(credits.where((v) => v == 'Alex ХУЙС').length, 1);
    expect(credits.where((v) => v == 'Alex Hope').length, 9999);
  });

  testWidgets('producer appears below original credit in both variants',
      (tester) async {
    for (final producer in ['Alex Hope', 'Alex ХУЙС']) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
        body: SplashCredits(producer: producer),
      )));
      final original = find.text('made by A.G.D. GANG');
      final added = find.text('produced by $producer');
      expect(original, findsOneWidget);
      expect(added, findsOneWidget);
      expect(tester.getTopLeft(added).dy,
          greaterThan(tester.getBottomLeft(original).dy));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('sort sheet scrolls on compact screen with large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data:
            MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)),
        child: child!,
      ),
      home: const Scaffold(body: SortButton()),
    ));
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -800));
    await tester.pumpAndSettle();
    expect(find.text('Сначала недавно открытые').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

