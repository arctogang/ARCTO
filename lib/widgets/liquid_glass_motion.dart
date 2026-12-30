import 'package:flutter/material.dart';

/// One shared clock for visible glass. Routes and controls keep their state.
class LiquidGlassMotion extends StatefulWidget {
  final bool enabled;
  final Widget child;
  const LiquidGlassMotion(
      {super.key, required this.enabled, required this.child});
  static Animation<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MotionScope>()?.animation ??
      const AlwaysStoppedAnimation<double>(0);
  @override
  State<LiquidGlassMotion> createState() => _LiquidGlassMotionState();
}

class _LiquidGlassMotionState extends State<LiquidGlassMotion>
    with SingleTickerProviderStateMixin {
  late final _clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 9));
  void _sync() {
    final running = widget.enabled &&
        !MediaQuery.of(context).disableAnimations &&
        !MediaQuery.highContrastOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (running && !_clock.isAnimating) _clock.repeat();
    if (!running && _clock.isAnimating) _clock.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant LiquidGlassMotion old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _MotionScope(animation: _clock, child: widget.child);
}

class _MotionScope extends InheritedWidget {
  final Animation<double> animation;
  const _MotionScope({required this.animation, required super.child});
  @override
  bool updateShouldNotify(_MotionScope oldWidget) =>
      oldWidget.animation != animation;
}
