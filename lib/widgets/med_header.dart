import 'package:flutter/material.dart';

/// Шапка «Евразийского движения» в цветах med.org.ru: синяя плашка
/// (#05558E), серо-голубая подпись и золотая восьмиконечная звезда.
class MedHeader extends StatelessWidget {
  const MedHeader({super.key});

  static const _blue = Color(0xFF05558E);
  static const _steel = Color(0xFFB3BED3);
  static const _gold = Color(0xFFE3B341);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _blue,
        border: Border.all(color: Colors.black, width: 1),
      ),
      child: Row(
        children: [
          ClipOval(
            child: Image.asset(
              'assets/images/med_ui/star.png',
              width: 54,
              height: 54,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'МЕЖДУНАРОДНОЕ',
                  style: TextStyle(
                    fontFamily: 'Arial',
                    fontSize: 12,
                    letterSpacing: 2,
                    color: _steel,
                  ),
                ),
                Text(
                  'ЕВРАЗИЙСКОЕ ДВИЖЕНИЕ',
                  style: TextStyle(
                    fontFamily: 'Arial',
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'информационно-аналитический портал · med.org.ru',
                  style: TextStyle(fontSize: 11, color: _gold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
