import 'package:arcto_reader_app/widgets/about_dialog.dart';
import 'package:arcto_reader_app/widgets/archive/archive_components.dart';
import 'package:arcto_reader_app/widgets/sort_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('library information shows its source and the app emblem',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ArctoAboutDialog()));
    expect(find.text('Арктогея · Arcto'), findsOneWidget);
    expect(find.text('https://arcto.apoliteia.ru/'), findsOneWidget);
    final image = tester.widget<Image>(find.byType(Image));
    expect(
        (image.image as AssetImage).assetName, 'assets/images/ouroboros.webp');
  });

  testWidgets('archive logo uses only the app name', (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Center(child: ArchiveLogo()))));
    expect(find.bySemanticsLabel('Arcto'), findsOneWidget);
  });

  testWidgets('sort sheet scrolls on compact screen with large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.5)),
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
