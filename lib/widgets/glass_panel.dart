import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/interface_style.dart';
import 'liquid_glass_motion.dart';

class GlassPanel extends StatefulWidget {
  final Widget child;
  final double radius;
  final bool blur;
  final EdgeInsetsGeometry padding;
  const GlassPanel(
      {super.key,
      required this.child,
      this.radius = 24,
      this.blur = true,
      this.padding = EdgeInsets.zero});
  @override
  State<GlassPanel> createState() => _GlassPanelState();
}

class _GlassPanelState extends State<GlassPanel>
    with SingleTickerProviderStateMixin {
  static Future<ui.FragmentProgram>? _program;
  late final _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 130),
      reverseDuration: const Duration(milliseconds: 500));
  final _point = ValueNotifier<Offset>(const Offset(.5, .5));
  ui.FragmentShader? _shader;
  bool _loadingShader = false;

  void _loadShader() {
    if (!widget.blur ||
        MediaQuery.of(context).disableAnimations ||
        MediaQuery.highContrastOf(context) ||
        _loadingShader ||
        _shader != null ||
        !ui.ImageFilter.isShaderFilterSupported) {
      return;
    }
    _loadingShader = true;
    (_program ??= ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag'))
        .then((program) {
      if (mounted) setState(() => _shader = program.fragmentShader());
    }).catchError((Object error) {
      debugPrint('Liquid glass uses blur fallback: $error');
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (usesGlass(context)) _loadShader();
  }

  void _locate(Offset local) {
    final box = context.findRenderObject();
    if (box is RenderBox && box.hasSize && box.size.shortestSide > 0) {
      _point.value = Offset((local.dx / box.size.width).clamp(0, 1),
          (local.dy / box.size.height).clamp(0, 1));
    }
  }

  @override
  void dispose() {
    _press.dispose();
    _point.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!usesGlass(context)) return widget.child;
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final reduced = MediaQuery.of(context).disableAnimations || highContrast;
    final ambient = LiquidGlassMotion.of(context);
    final motion = Listenable.merge([ambient, _press, _point]);
    return Listener(
      onPointerDown: (e) {
        if (!reduced) {
          _locate(e.localPosition);
          _press.forward();
        }
      },
      onPointerMove: (e) {
        if (!reduced) _locate(e.localPosition);
      },
      onPointerUp: (_) => _press.reverse(),
      onPointerCancel: (_) => _press.reverse(),
      child: MouseRegion(
        onHover: (e) {
          if (!reduced) {
            _locate(e.localPosition);
            _press.animateTo(.35);
          }
        },
        onExit: (_) => _press.reverse(),
        child: AnimatedBuilder(
            animation: motion,
            child: Padding(padding: widget.padding, child: widget.child),
            builder: (context, child) {
              final pressure =
                  reduced ? 0.0 : Curves.easeOutCubic.transform(_press.value);
              final phase = reduced ? 0.0 : ambient.value * math.pi * 2;
              // One light source, with a small continuous breathing movement.
              final drifting = Offset(
                  .24 + math.sin(phase) * .025, .14 + math.cos(phase) * .02);
              final light =
                  Offset.lerp(drifting, _point.value, pressure * .28)!;
              ui.ImageFilter filter = ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6);
              if (_shader != null && !reduced) {
                _shader!
                  ..setFloat(2, pressure)
                  ..setFloat(3,
                      widget.radius * MediaQuery.devicePixelRatioOf(context));
                filter = ui.ImageFilter.compose(
                    outer: ui.ImageFilter.shader(_shader!),
                    inner: ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2));
              }
              Widget surface = CustomPaint(
                foregroundPainter: GlassReflectionPainter(
                    phase: phase,
                    light: light,
                    pressure: pressure,
                    radius: widget.radius,
                    dark: dark),
                child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.radius),
                      gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            colors.surface.withValues(
                                alpha: highContrast
                                    ? 1
                                    : widget.blur
                                        ? (dark ? .48 : .38)
                                        : (dark ? .24 : .18)),
                            colors.surface.withValues(
                                alpha: highContrast
                                    ? 1
                                    : widget.blur
                                        ? (dark ? .36 : .24)
                                        : (dark ? .14 : .1)),
                          ]),
                    ),
                    child: child),
              );
              if (widget.blur && !highContrast) {
                surface = BackdropFilter(filter: filter, child: surface);
              }
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .001)
                  ..rotateX((light.dy - .5) * -.045 * pressure)
                  ..rotateY((light.dx - .5) * .045 * pressure)
                  ..scaleByDouble(
                      1 - .018 * pressure, 1 - .018 * pressure, 1, 1),
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(widget.radius),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black
                                  .withValues(alpha: dark ? .24 : .1),
                              blurRadius:
                                  (widget.blur ? 14 : 5) * (1 - pressure * .25),
                              offset: Offset(
                                  (light.dx - .5) * -2, widget.blur ? 4 : 1)),
                        ]),
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(widget.radius),
                        child: surface)),
              );
            }),
      ),
    );
  }
}

/// One subtle moving rim, painted behind content with a transparent interior.
class GlassReflectionPainter extends CustomPainter {
  final double phase, pressure, radius;
  final Offset light;
  final bool dark;
  const GlassReflectionPainter(
      {required this.phase,
      required this.light,
      required this.pressure,
      required this.radius,
      required this.dark});
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    const stroke = .8;
    final effectiveRadius = radius.clamp(0.0, size.shortestSide / 2);
    final shape = RRect.fromRectAndRadius(rect.deflate(stroke / 2),
        Radius.circular(math.max(0, effectiveRadius - stroke / 2)));
    // Draw one restrained contour behind the child. Never sweep light over text.
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..shader = SweepGradient(
        center: Alignment(light.dx * 2 - 1, light.dy * 2 - 1),
        startAngle: math.sin(phase) * .035,
        endAngle: math.sin(phase) * .035 + math.pi * 2,
        colors: [
          Colors.white.withValues(alpha: dark ? .09 : .14),
          Colors.white.withValues(alpha: .26 + pressure * .12),
          Colors.white.withValues(alpha: dark ? .06 : .1),
          Colors.white.withValues(alpha: .16),
          Colors.white.withValues(alpha: dark ? .09 : .14),
        ],
        stops: const [0, .2, .5, .75, 1],
      ).createShader(rect);
    canvas.drawRRect(shape, rim);
  }

  @override
  bool shouldRepaint(GlassReflectionPainter old) =>
      old.phase != phase ||
      old.light != light ||
      old.pressure != pressure ||
      old.radius != radius ||
      old.dark != dark;
}
