import 'package:flutter/material.dart';

/// Оригинальный декоративный медальон-логотип в тёплой винтажной палитре,
/// перекликающейся с оформлением сайта, но не копирующий его графику.
class ArctoLogo extends StatelessWidget {
  final double size;

  const ArctoLogo({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [Color(0xFFF3E6C8), Color(0xFFD8C093)],
        ),
        border: Border.all(
          color: const Color(0xFF3E2A18),
          width: size * 0.045,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: size * 0.08,
            offset: Offset(0, size * 0.02),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Container(
        width: size * 0.78,
        height: size * 0.78,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: const Color(0xFF6B3F26),
            width: size * 0.02,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          'Ѧ',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: size * 0.42,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF4A2C17),
            height: 1,
          ),
        ),
      ),
    );
  }
}
