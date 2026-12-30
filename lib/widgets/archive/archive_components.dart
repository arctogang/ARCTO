import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/archive_theme.dart';

String? archivePortrait(String author) {
  // Match verified aliases; relatives and surname-only labels use initials.
  final name = author.toLowerCase().replaceAll(RegExp(r'[\s.]'), '');
  if (const {
    'еголовин',
    'евгенийголовин',
    'евгенийвсеволодовичголовин',
    'головиневгенийвсеволодович'
  }.contains(name)) {
    return 'assets/images/golovin_ui/EVG-header2.jpg.webp';
  }
  if (const {
    'адугин',
    'aдугин',
    'агдугин',
    'александрдугин',
    'александргельевичдугин',
    'дугиналександргельевич'
  }.contains(name)) {
    return 'assets/images/articles/images.evrazia.org_images_dugin_dolce.jpg.webp';
  }
  return null;
}

class ArchiveMeta extends StatelessWidget {
  final String text;
  const ArchiveMeta(this.text, {super.key});
  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: Theme.of(context).textTheme.labelSmall);
}

class ArchiveLogo extends StatelessWidget {
  const ArchiveLogo({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Arctogang',
      image: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
            child: SizedBox(
                width: 212,
                height: 28,
                child: CustomPaint(
                    painter: _LogoPainter(
                        Theme.of(context).colorScheme.onSurface)))),
        const SizedBox(width: 8),
        Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
                color: ArchiveTokens.signal(context), shape: BoxShape.circle)),
      ]));
}

class _LogoPainter extends CustomPainter {
  final Color color;
  _LogoPainter(this.color);
  static const letters = {
    'A': ['01110', '10001', '10001', '11111', '10001', '10001', '10001'],
    'R': ['11110', '10001', '10001', '11110', '10100', '10010', '10001'],
    'C': ['01111', '10000', '10000', '10000', '10000', '10000', '01111'],
    'T': ['11111', '00100', '00100', '00100', '00100', '00100', '00100'],
    'O': ['01110', '10001', '10001', '10001', '10001', '10001', '01110'],
    'G': ['01111', '10000', '10000', '10111', '10001', '10001', '01111'],
    'N': ['10001', '11001', '11001', '10101', '10011', '10011', '10001'],
  };
  @override
  void paint(Canvas canvas, Size size) {
    const title = 'ARCTOGANG';
    final step = math.min(size.width / (title.length * 6 - 1), size.height / 7);
    final paint = Paint()..color = color;
    for (var c = 0; c < title.length; c++) {
      final glyph = letters[title[c]]!;
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 5; x++) {
          if (glyph[y][x] == '1') {
            canvas.drawCircle(Offset((c * 6 + x + .5) * step, (y + .5) * step),
                step * .31, paint);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.color != color;
}

class ArchiveImage extends StatefulWidget {
  final String? asset;
  final String name;
  final double? height;
  final bool openOriginal;
  final BoxFit fit;
  static Future<void> preload(Iterable<String> assets) async {
    await Future.wait(assets.map(_ArchiveImageState._load));
  }

  const ArchiveImage(
      {super.key,
      this.asset,
      this.name = '',
      this.height,
      this.openOriginal = false,
      this.fit = BoxFit.cover});
  @override
  State<ArchiveImage> createState() => _ArchiveImageState();
}

class _ArchiveImageState extends State<ArchiveImage> {
  static final _cache = <String, Future<ui.Image>>{};
  late Future<ui.Image>? _image =
      widget.asset == null ? null : _load(widget.asset!);
  static Future<ui.Image> _load(String path) =>
      _cache.putIfAbsent(path, () async {
        final data = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            targetWidth: 180);
        final frame = await codec.getNextFrame();
        final image = frame.image;
        final raw =
            (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        final pixels = Uint8List.fromList(
            raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes));
        const bayer = [
          [0, 8, 2, 10],
          [12, 4, 14, 6],
          [3, 11, 1, 9],
          [15, 7, 13, 5]
        ];
        for (var y = 0; y < image.height; y++) {
          for (var x = 0; x < image.width; x++) {
            final i = (y * image.width + x) * 4;
            final luma = (pixels[i] * .299 +
                    pixels[i + 1] * .587 +
                    pixels[i + 2] * .114) /
                255;
            final v = luma > (bayer[y % 4][x % 4] + .5) / 16 ? 245 : 16;
            pixels[i] = v;
            pixels[i + 1] = v;
            pixels[i + 2] = v;
            pixels[i + 3] = 255;
          }
        }
        final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
        final desc = ui.ImageDescriptor.raw(buffer,
            width: image.width,
            height: image.height,
            pixelFormat: ui.PixelFormat.rgba8888);
        final resultCodec = await desc.instantiateCodec();
        final result = (await resultCodec.getNextFrame()).image;
        codec.dispose();
        image.dispose();
        resultCodec.dispose();
        desc.dispose();
        buffer.dispose();
        return result;
      });
  @override
  void didUpdateWidget(ArchiveImage old) {
    super.didUpdateWidget(old);
    if (old.asset != widget.asset) {
      _image = widget.asset == null ? null : _load(widget.asset!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s.characters.first)
        .join();
    final fallback = ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: Center(
            child: Text(initial,
                style: Theme.of(context).textTheme.headlineMedium)));
    final content = SizedBox(
        height: widget.height,
        width: double.infinity,
        child: _image == null
            ? fallback
            : FutureBuilder<ui.Image>(
                future: _image,
                builder: (context, s) => s.hasData
                    ? RawImage(
                        image: s.data,
                        fit: widget.fit,
                        filterQuality: FilterQuality.none)
                    : fallback));
    if (!widget.openOriginal || widget.asset == null) return content;
    return InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => Scaffold(
                appBar: AppBar(title: Text(widget.name)),
                body: Center(
                    child: InteractiveViewer(
                        child: Image.asset(widget.asset!)))))),
        child: content);
  }
}

class ArchiveDots extends StatelessWidget {
  final double progress;
  const ArchiveDots({super.key, required this.progress});
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Прочитано ${(progress.clamp(0, 1) * 100).round()} процентов',
      child: SizedBox(
          height: 8,
          child: LayoutBuilder(
              builder: (context, box) => CustomPaint(
                  size: Size(box.maxWidth, 8),
                  painter: _DotsPainter(
                      progress,
                      Theme.of(context).colorScheme.onSurface,
                      Theme.of(context).colorScheme.outlineVariant,
                      ArchiveTokens.signal(context))))));
}

class _DotsPainter extends CustomPainter {
  final double progress;
  final Color foreground, muted, signal;
  _DotsPainter(this.progress, this.foreground, this.muted, this.signal);
  @override
  void paint(Canvas canvas, Size size) {
    final current = (progress.clamp(0, 1) * 39).round();
    for (var i = 0; i < 40; i++) {
      canvas.drawCircle(
          Offset(3 + (size.width - 6) * i / 39, 4),
          i == current && progress > 0 ? 3 : 1.6,
          Paint()
            ..color = i == current && progress > 0
                ? signal
                : i < current
                    ? foreground
                    : muted);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) =>
      old.progress != progress ||
      old.foreground != foreground ||
      old.muted != muted ||
      old.signal != signal;
}
