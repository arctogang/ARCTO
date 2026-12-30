import 'dart:math';

import 'package:flutter/material.dart';

/// Выбор делается один раз при создании заставки, а не при её перерисовках.
String chooseProducerCredit(Random random) =>
    random.nextInt(10000) == 0 ? 'Alex ХУЙС' : 'Alex Hope';

class SplashCredits extends StatelessWidget {
  final String producer;
  const SplashCredits({super.key, required this.producer});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'made by A.G.D. GANG',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
              color: Color(0xFF8B6B4A),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'produced by $producer',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              letterSpacing: 1,
              color: Color(0xFF8B6B4A),
            ),
          ),
        ],
      );
}
