import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Shared motion choices adapted from Open UI, without changing visual tokens.
abstract final class ArctoMotion {
  static const enter = Duration(milliseconds: 300);
  static const exit = Duration(milliseconds: 220);
  static const settle = Duration(milliseconds: 280);
  static const Curve settleCurve = _DampedSettleCurve();
  static const Curve exitCurve = Cubic(.4, 0, 1, 1);
  static const swipeSpring =
      SpringDescription(mass: 1, stiffness: 500, damping: 45);

  static AnimationStyle sheetStyle(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: enter,
              reverseDuration: exit,
              curve: settleCurve,
              reverseCurve: exitCurve);
}

/// Normalised critically damped step response: stable endpoints, no overshoot.
class _DampedSettleCurve extends Curve {
  const _DampedSettleCurve();
  @override
  double transformInternal(double t) {
    const rate = 8.5;
    final end = 1 - (1 + rate) * math.exp(-rate);
    return (1 - (1 + rate * t) * math.exp(-rate * t)) / end;
  }
}
