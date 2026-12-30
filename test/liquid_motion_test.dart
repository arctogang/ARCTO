import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';
import 'package:arcto_reader_app/theme/interface_style.dart';
import 'package:arcto_reader_app/widgets/glass_panel.dart';
import 'package:arcto_reader_app/widgets/liquid_glass_motion.dart';
import 'package:arcto_reader_app/widgets/liquid_navigation_bar.dart';

void main() {
  testWidgets(
      'reflections change over time and track touch without stealing taps',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
        theme: withInterfaceStyle(
            lightThemeFor(AppSite.arcto), InterfaceStyle.glass),
        home: LiquidGlassMotion(
            enabled: true,
            child: Scaffold(
                body: Center(
                    child: GlassPanel(
                        child: SizedBox(
                            width: 250,
                            height: 100,
                            child: TextButton(
                                onPressed: () => tapped = true,
                                child: const Text('Touch')))))))));
    GlassReflectionPainter reflection() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.foregroundPainter ?? w.painter)
        .whereType<GlassReflectionPainter>()
        .first;
    final initial = reflection().phase;
    await tester.pump(const Duration(milliseconds: 500));
    expect(reflection().phase, greaterThan(initial));
    final gesture =
        await tester.startGesture(tester.getCenter(find.text('Touch')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(reflection().pressure, greaterThan(.5));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tapped, isTrue);
    expect(reflection().pressure, 0);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'liquid lens travels through intermediate positions and supports drag',
      (tester) async {
    var selected = 0;
    late StateSetter update;
    await tester.pumpWidget(MaterialApp(
        theme: withInterfaceStyle(
            darkThemeFor(AppSite.arcto), InterfaceStyle.glass),
        home: StatefulBuilder(builder: (context, setState) {
          update = setState;
          return Scaffold(
              bottomNavigationBar: LiquidNavigationBar(
                  selectedIndex: selected,
                  onSelected: (i) => update(() => selected = i)));
        })));
    final lens = find.byKey(const ValueKey('liquid-navigation-lens'));
    final start = tester.getCenter(lens).dx;
    await tester.tap(find.text('Сайты'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final middle = tester.getCenter(lens).dx;
    await tester.pumpAndSettle();
    final end = tester.getCenter(lens).dx;
    expect(middle, greaterThan(start));
    expect(middle, lessThan(end));
    expect(selected, 3);
    await tester.drag(find.byType(LiquidNavigationBar), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(selected, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion stops ambient highlights', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: withInterfaceStyle(
            lightThemeFor(AppSite.arcto), InterfaceStyle.glass),
        home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: LiquidGlassMotion(
                enabled: true,
                child: Scaffold(
                    body: GlassPanel(
                        child: SizedBox(width: 100, height: 100)))))));
    await tester.pumpAndSettle();
    final painters = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.foregroundPainter ?? w.painter)
        .whereType<GlassReflectionPainter>();
    expect(painters.first.phase, 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('optional animation preview', (tester) async {
    final output = Platform.environment['ARCTO_MOTION_DIR'];
    if (output == null) return;
    final fonts = {
      'Georgia': 'C:/Windows/Fonts/georgia.ttf',
      'MaterialIcons':
          '${Platform.environment['FLUTTER_ROOT'] ?? 'flutter'}/bin/cache/artifacts/material_fonts/materialicons-regular.otf'
    };
    await tester.runAsync(() async {
      for (final entry in fonts.entries) {
        final loader = FontLoader(entry.key)
          ..addFont(Future.value(
              ByteData.sublistView(await File(entry.value).readAsBytes())));
        await loader.load();
      }
    });
    tester.view.physicalSize = const Size(390, 520);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    var selected = 0;
    late StateSetter update;
    await tester.pumpWidget(MaterialApp(
        theme: withInterfaceStyle(
            darkThemeFor(AppSite.arcto), InterfaceStyle.glass),
        home: RepaintBoundary(
            key: key,
            child: LiquidGlassMotion(
                enabled: true,
                child: StatefulBuilder(builder: (context, setState) {
                  update = setState;
                  return Scaffold(
                      backgroundColor: const Color(0xFF182536),
                      body: Stack(children: [
                        Positioned(
                            left: -60,
                            top: 70,
                            child: Container(
                                width: 300,
                                height: 300,
                                decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(colors: [
                                      Color(0xFF587E9E),
                                      Color(0xFF182536)
                                    ])))),
                        Positioned(
                            right: -70,
                            bottom: -30,
                            child: Container(
                                width: 300,
                                height: 300,
                                decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(colors: [
                                      Color(0xFF78604B),
                                      Color(0xFF182536)
                                    ])))),
                        const Center(
                            child: GlassPanel(
                                radius: 36,
                                padding: EdgeInsets.all(32),
                                child: SizedBox(
                                    width: 245,
                                    height: 150,
                                    child: Icon(Icons.auto_stories_outlined,
                                        size: 64, color: Colors.white)))),
                      ]),
                      bottomNavigationBar: LiquidNavigationBar(
                          selectedIndex: selected,
                          onSelected: (i) => update(() => selected = i)));
                })))));
    await tester.pump();
    await tester.runAsync(() => Directory(output).create(recursive: true));
    for (var frame = 0; frame < 30; frame++) {
      if (frame == 8) await tester.tap(find.text('Сайты'));
      if (frame == 20) await tester.tap(find.text('Авторы'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$output/frame_${frame.toString().padLeft(2, '0')}.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox());
  });
}
