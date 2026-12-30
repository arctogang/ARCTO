import 'package:flutter/material.dart';

/// Шапка «Боевого устава» в виде красного переплёта с золотым тиснением.
class Bu3Header extends StatelessWidget {
  const Bu3Header({super.key});

  static const _red = Color(0xFFA8141C);
  static const _gold = Color(0xFFE3C56A);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: _red,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _gold, width: 1.2),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'МИНИСТЕРСТВО ОБОРОНЫ РОССИЙСКОЙ ФЕДЕРАЦИИ',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
              color: _gold,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Image.asset(
                'assets/images/bu3_ui/emblem.png',
                width: 64,
                height: 58,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'БОЕВОЙ УСТАВ',
                      style: TextStyle(
                        fontSize: 22,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                        color: _gold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'ПО ПОДГОТОВКЕ И ВЕДЕНИЮ\nОБЩЕВОЙСКОВОГО БОЯ',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.bold,
                        color: _gold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Часть 3 · Взвод, отделение, танк · 2005',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: Color(0xFFF3D98A)),
          ),
        ],
      ),
    );
  }
}
