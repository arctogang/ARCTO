import 'package:flutter/material.dart';
import '../theme/arcto_motion.dart';

String playbackSpeedLabel(double value) =>
    '${value.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '').replaceFirst(RegExp(r'\.0$'), '')}×';

/// Open UI / Spotify 0606: a moving ruler under a fixed selection marker.
/// The surrounding surface deliberately inherits the existing Arcto theme.
Future<void> showPlaybackSpeedSheet(BuildContext context,
    {required double initialValue,
    required Future<void> Function(double) onChanged}) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    sheetAnimationStyle: ArctoMotion.sheetStyle(context),
    builder: (_) =>
        PlaybackSpeedSheet(initialValue: initialValue, onChanged: onChanged),
  );
}

class PlaybackSpeedSheet extends StatefulWidget {
  final double initialValue;
  final Future<void> Function(double) onChanged;

  const PlaybackSpeedSheet(
      {super.key, required this.initialValue, required this.onChanged});

  @override
  State<PlaybackSpeedSheet> createState() => _PlaybackSpeedSheetState();
}

class _PlaybackSpeedSheetState extends State<PlaybackSpeedSheet> {
  late double _value;
  late double _applied;
  bool _dragging = false;
  bool _busy = false;
  String? _error;
  final _rulerFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue.clamp(.5, 2);
    _applied = _value;
  }

  double _snap(double value) => (value.clamp(.5, 2) * 20).round() / 20;

  @override
  void dispose() {
    _rulerFocus.dispose();
    super.dispose();
  }

  Future<void> _apply(double value) async {
    if (_busy) return;
    final restoreFocus = _rulerFocus.hasFocus;
    final next = _snap(value);
    setState(() {
      _value = next;
      _dragging = false;
      _error = null;
    });
    if (next == _applied) return;
    setState(() => _busy = true);
    try {
      await widget.onChanged(next);
      if (mounted) setState(() => _applied = next);
    } catch (_) {
      if (mounted) {
        setState(() {
          _value = _applied;
          _error = 'Не удалось изменить скорость. Попробуйте ещё раз.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (restoreFocus) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && ModalRoute.of(context)?.isCurrent == true) {
              _rulerFocus.requestFocus();
            }
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
                child: Text('Скорость воспроизведения',
                    style: theme.textTheme.titleLarge)),
            IconButton(
                tooltip: 'Закрыть',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close)),
          ]),
          const SizedBox(height: 8),
          Text(playbackSpeedLabel(_value),
              key: const ValueKey('speed-readout'),
              style: theme.textTheme.displaySmall?.copyWith(
                  color: _value == 1 ? colors.onSurface : colors.primary)),
          const SizedBox(height: 8),
          SizedBox(
            height: 88,
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: _value, end: _value),
                    duration: reducedMotion || _dragging
                        ? Duration.zero
                        : ArctoMotion.settle,
                    curve: ArctoMotion.settleCurve,
                    builder: (_, value, __) => CustomPaint(
                        painter: _SpeedRulerPainter(
                            value: value,
                            color: colors.onSurfaceVariant,
                            accent: colors.primary,
                            labelStyle: theme.textTheme.labelSmall!.copyWith(
                                fontSize: 12, color: colors.onSurfaceVariant),
                            textScaler: MediaQuery.textScalerOf(context))),
                  ),
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 1,
                  activeTrackColor: Colors.transparent,
                  inactiveTrackColor: Colors.transparent,
                  disabledActiveTrackColor: Colors.transparent,
                  disabledInactiveTrackColor: Colors.transparent,
                  activeTickMarkColor: Colors.transparent,
                  inactiveTickMarkColor: Colors.transparent,
                  disabledActiveTickMarkColor: Colors.transparent,
                  disabledInactiveTickMarkColor: Colors.transparent,
                  thumbShape: SliderComponentShape.noThumb,
                  overlayShape: SliderComponentShape.noOverlay,
                  showValueIndicator: ShowValueIndicator.never,
                ),
                child: Semantics(
                  label: 'Скорость воспроизведения',
                  child: Slider(
                    key: const ValueKey('speed-ruler'),
                    focusNode: _rulerFocus,
                    value: _value,
                    min: .5,
                    max: 2,
                    divisions: 30,
                    semanticFormatterCallback: playbackSpeedLabel,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() {
                              _dragging = true;
                              _value = _snap(value);
                            }),
                    onChangeEnd: _busy ? null : _apply,
                  ),
                ),
              ),
            ]),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(
                tooltip: 'Медленнее на 0,05',
                onPressed:
                    _busy || _value <= .5 ? null : () => _apply(_value - .05),
                icon: const Icon(Icons.remove)),
            const Flexible(child: Text('Шаг 0,05×')),
            IconButton(
                tooltip: 'Быстрее на 0,05',
                onPressed:
                    _busy || _value >= 2 ? null : () => _apply(_value + .05),
                icon: const Icon(Icons.add)),
          ]),
          const SizedBox(height: 8),
          Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final speed in const [.75, 1.0, 1.25, 1.5, 2.0])
                  ChoiceChip(
                      key: ValueKey('speed-$speed'),
                      label: Text(playbackSpeedLabel(speed)),
                      selected: _value == speed,
                      onSelected: _busy ? null : (_) => _apply(speed)),
              ]),
          const SizedBox(height: 16),
          const Text(
              'Для сохранённой озвучки. Скорость запоминается; '
              'исходная запись и файл экспорта не меняются.',
              textAlign: TextAlign.center),
          if (_error != null)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                    liveRegion: true,
                    child:
                        Text(_error!, style: TextStyle(color: colors.error)))),
        ]),
      ),
    );
  }
}

class _SpeedRulerPainter extends CustomPainter {
  final double value;
  final Color color;
  final Color accent;
  final TextStyle labelStyle;
  final TextScaler textScaler;
  _SpeedRulerPainter(
      {required this.value,
      required this.color,
      required this.accent,
      required this.labelStyle,
      required this.textScaler});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()..strokeWidth = 1.5;
    // The ruler moves; the centre marker remains anchored across selections.
    for (var i = 0; i <= 30; i++) {
      final tick = .5 + i * .05;
      final x = size.width / 2 + (tick - value) * 240;
      if (x < 0 || x > size.width) continue;
      final major = i % 5 == 0;
      final fade =
          (1 - (x - size.width / 2).abs() / (size.width / 2)).clamp(.15, 1.0);
      paint.color = color.withValues(alpha: fade);
      canvas.drawLine(Offset(x, 14), Offset(x, major ? 42 : 30), paint);
      if (major) {
        final text = TextPainter(
            text: TextSpan(text: playbackSpeedLabel(tick), style: labelStyle),
            textDirection: TextDirection.ltr,
            textScaler: textScaler)
          ..layout();
        text.paint(canvas, Offset(x - text.width / 2, 50));
        text.dispose();
      }
    }
    paint
      ..color = accent
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
        Offset(size.width / 2, 6), Offset(size.width / 2, 44), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpeedRulerPainter oldDelegate) =>
      value != oldDelegate.value ||
      color != oldDelegate.color ||
      accent != oldDelegate.accent ||
      labelStyle != oldDelegate.labelStyle ||
      textScaler != oldDelegate.textScaler;
}
