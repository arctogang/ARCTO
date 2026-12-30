import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arcto_reader_app/widgets/glass_panel.dart';

void main() {
  test('animated reflections never paint a veil over the interior', () async {
    for (final size in [const Size(200, 80), const Size(44, 32)]) {
      for (final phase in [0.0, 1.5, 4.0]) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        GlassReflectionPainter(
                phase: phase,
                light: const Offset(.2, .8),
                pressure: 1,
                radius: 999,
                dark: true)
            .paint(canvas, size);
        final picture = recorder.endRecording();
        final image =
            await picture.toImage(size.width.toInt(), size.height.toInt());
        final bytes =
            await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        for (var y = size.height.toInt() ~/ 3; y < size.height * 2 / 3; y++) {
          for (var x = size.width.toInt() ~/ 3; x < size.width * 2 / 3; x++) {
            expect(bytes!.getUint8((y * size.width.toInt() + x) * 4 + 3), 0,
                reason: 'Interior must remain transparent at phase $phase');
          }
        }
        final top = bytes!.getUint8((size.width.toInt() ~/ 2) * 4 + 3);
        expect(top, greaterThan(0),
            reason: 'The rounded rim should still be visible');
        image.dispose();
        picture.dispose();
      }
    }
  });
}
