import 'package:flutter/material.dart';

/// Шапка «Элементов» как на elements.lenin.ru: чёрный фон, золотой
/// объёмный логотип и серая подпись «Евразийское Обозрение».
class ElementsHeader extends StatelessWidget {
  const ElementsHeader({super.key});

  static const _yellow = Color(0xFFECD00D);
  static const _grey = Color(0xFFCCCCCC);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: Colors.black,
        border: Border.all(color: const Color(0xFF993333), width: 1.5),
      ),
      child: Column(
        children: [
          Image.asset(
            'assets/images/elements_ui/logo.png',
            height: 58,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 6),
          const Text(
            'Евразийское Обозрение',
            style: TextStyle(
              fontFamily: 'Arial',
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: _grey,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'д о с ь е   ·   № 1–9   ·   1992–1998',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: _yellow,
            ),
          ),
        ],
      ),
    );
  }
}
