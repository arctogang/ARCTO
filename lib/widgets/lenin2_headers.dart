import 'package:flutter/material.dart';

/// Шапка «Барсука»: логотип журнала на белой странице.
class BarsukHeader extends StatelessWidget {
  const BarsukHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD01818), width: 2),
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/images/barsuk_ui/logo.png', fit: BoxFit.fitWidth),
          ),
          const SizedBox(height: 4),
          const Text(
            'Журнал для детей · The Badger Journal',
            style: TextStyle(
              fontFamily: 'Verdana',
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF3C8D2F),
            ),
          ),
        ],
      ),
    );
  }
}

/// Шапка EOWN: чёрные антиквенные буквы на красной плашке.
class EownHeader extends StatelessWidget {
  const EownHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      color: const Color(0xFFFF0000),
      child: const Column(
        children: [
          Text(
            'END OF THE WORLD NEWS',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Times New Roman',
              fontSize: 22,
              letterSpacing: 2,
              color: Colors.black,
            ),
          ),
          SizedBox(height: 2),
          Text(
            'We don\'t own words, now nobody owns anything',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Times New Roman',
              fontSize: 12,
              fontStyle: FontStyle.italic,
              color: Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}

/// Шапка «Ур-Реалиста»: красно-чёрный знак лейбла на лавандовом поле.
class UrRealistHeader extends StatelessWidget {
  const UrRealistHeader({super.key});

  static const _navy = Color(0xFF000088);
  static const _plum = Color(0xFF770055);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFAA99DD),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _navy, width: 1),
      ),
      child: Row(
        children: [
          Image.asset('assets/images/urrealist_ui/logo.png', height: 72),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'UR-REALIST RECORDS',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: _navy,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'культовый лейбл :ЛЕНИН:а · альбомы и тексты',
                  style: TextStyle(fontSize: 12, color: _plum),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
