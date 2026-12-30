import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

class _Symbol {
  final String title;
  final IconData icon;
  final int payout;

  const _Symbol(this.title, this.icon, this.payout);
}

const _gold = Color(0xFFC8A54A);
const _goldLight = Color(0xFFE7CE8A);
const _ink = Color(0xFF0B0B0C);
const _ruin = Color(0xFF7A1F1F);

const List<_Symbol> _symbols = [
  _Symbol('Оседлать тигра', Icons.pets, 50),
  _Symbol('Приветственный моноколь', Icons.remove_red_eye, 40),
  _Symbol('Восстание против\nсовременного мира', Icons.whatshot, 35),
  _Symbol('Люди и руины', Icons.account_balance, 25),
  _Symbol('Метафизика пола', Icons.all_inclusive, 20),
  _Symbol('Герметическая традиция', Icons.science, 15),
  _Symbol('Лук и булава', Icons.gavel, 10),
  _Symbol('Языческий империализм', Icons.shield, 10),
];

const List<String> _oracles = [
  'Стоять среди руин — тоже позиция.',
  'Différencier: отличайся, а не отличайся ради отличия.',
  'Апофеоз проигрыша: ставка сделана, тигр не спешит.',
  'Кто оседлал тигра, тот не сходит на середине барабана.',
  'Дифференцированный человек не играет. Но проверяет комбинацию.',
  'Случай — это низшая форма судьбы.',
];

class CasinoScreen extends StatefulWidget {
  const CasinoScreen({super.key});

  @override
  State<CasinoScreen> createState() => _CasinoScreenState();
}

class _CasinoScreenState extends State<CasinoScreen> {
  static const _reelCount = 3;
  static const _spinCost = 10;

  final _random = Random();
  final List<int> _reels = [0, 1, 2];
  final List<bool> _spinning = List.filled(_reelCount, false);
  final List<Timer?> _timers = List.filled(_reelCount, null);

  int _credits = 100;
  int _lastWin = 0;
  String _message = 'Ставка 10 монет. Монеты воображаемые, как и прогресс.';

  bool get _busy => _spinning.any((s) => s);

  @override
  void dispose() {
    for (final t in _timers) {
      t?.cancel();
    }
    super.dispose();
  }

  void _spin() {
    if (_busy) return;
    if (_credits < _spinCost) {
      setState(() {
        _credits = 100;
        _lastWin = 0;
        _message = 'Касса Традиции восстановлена: 100 монет из ниоткуда.';
      });
      return;
    }

    setState(() {
      _credits -= _spinCost;
      _lastWin = 0;
      _message = 'Барабаны вращаются...';
      for (var i = 0; i < _reelCount; i++) {
        _spinning[i] = true;
      }
    });

    for (var i = 0; i < _reelCount; i++) {
      _timers[i]?.cancel();
      _timers[i] = Timer.periodic(const Duration(milliseconds: 80), (timer) {
        if (!mounted) return;
        setState(() => _reels[i] = _random.nextInt(_symbols.length));
      });

      Future.delayed(Duration(milliseconds: 900 + i * 500), () {
        if (!mounted) return;
        _timers[i]?.cancel();
        setState(() {
          _reels[i] = _random.nextInt(_symbols.length);
          _spinning[i] = false;
        });
        if (!_busy) _settle();
      });
    }
  }

  void _settle() {
    final a = _reels[0];
    final b = _reels[1];
    final c = _reels[2];
    var win = 0;
    String text;

    if (a == b && b == c) {
      win = _symbols[a].payout * 3;
      text = 'Триада Традиции: ${_symbols[a].title.replaceAll('\n', ' ')}.';
    } else if (a == b || b == c || a == c) {
      final pairIndex = a == b || a == c ? a : b;
      win = _symbols[pairIndex].payout;
      text = 'Пара удержана. Дифференцированный человек одобряет.';
    } else {
      text = _oracles[_random.nextInt(_oracles.length)];
    }

    setState(() {
      _credits += win;
      _lastWin = win;
      _message = text;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ink,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: _gold),
        title: const Text(
          'Казино ТрадиционалЪ',
          style: TextStyle(
            color: _gold,
            fontFamily: 'serif',
            letterSpacing: 1.2,
          ),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1.2,
            colors: [Color(0xFF1B1409), _ink],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              children: [
                const _CasinoTitle(),
                const SizedBox(height: 16),
                _ReelsPanel(
                  reels: _reels,
                  spinning: _spinning,
                ),
                const SizedBox(height: 16),
                _Marquee(message: _message, win: _lastWin),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _Counter(label: 'Монеты', value: '$_credits'),
                    const _Counter(label: 'Ставка', value: '$_spinCost'),
                    _Counter(
                      label: 'Выигрыш',
                      value: _lastWin > 0 ? '+$_lastWin' : '—',
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _LeverButton(
                  busy: _busy,
                  empty: _credits < _spinCost,
                  onPressed: _spin,
                ),
                const SizedBox(height: 20),
                const _PayTable(),
                const SizedBox(height: 16),
                const Text(
                  'Ставки воображаемые. Выигрыш — духовный.\n'
                  'Заведение не несёт ответственности за упадок Кали-юги.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF8A7A52),
                    fontSize: 11,
                    height: 1.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CasinoTitle extends StatelessWidget {
  const _CasinoTitle();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: _gold, width: 1.5),
            borderRadius: BorderRadius.circular(14),
            color: Colors.black.withValues(alpha: 0.35),
          ),
          child: const Column(
            children: [
              Text(
                'КАЗИНО',
                style: TextStyle(
                  color: _goldLight,
                  fontSize: 26,
                  letterSpacing: 8,
                  fontFamily: 'serif',
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'ТРАДИЦИОНАЛЪ',
                style: TextStyle(
                  color: _gold,
                  fontSize: 20,
                  letterSpacing: 4,
                  fontFamily: 'serif',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'ЮЛIУСЪ ЭВОЛА · игорный домъ для дифференцированнаго человѣка',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF9A8756),
            fontSize: 12,
            fontFamily: 'serif',
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

class _ReelsPanel extends StatelessWidget {
  final List<int> reels;
  final List<bool> spinning;

  const _ReelsPanel({required this.reels, required this.spinning});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF14100A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _gold.withValues(alpha: 0.7), width: 2),
        boxShadow: [
          BoxShadow(
            color: _gold.withValues(alpha: 0.12),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < reels.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i == reels.length - 1 ? 0 : 8),
                child: _Reel(
                  symbol: _symbols[reels[i]],
                  spinning: spinning[i],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Reel extends StatelessWidget {
  final _Symbol symbol;
  final bool spinning;

  const _Reel({required this.symbol, required this.spinning});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 150,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2A2318), Color(0xFF0E0B06), Color(0xFF2A2318)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: spinning ? _ruin : _gold.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedScale(
            scale: spinning ? 0.85 : 1,
            duration: const Duration(milliseconds: 150),
            child: Icon(symbol.icon, size: 42, color: _goldLight),
          ),
          const SizedBox(height: 10),
          Text(
            symbol.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _gold,
              fontSize: 11,
              height: 1.25,
              fontFamily: 'serif',
            ),
          ),
        ],
      ),
    );
  }
}

class _Marquee extends StatelessWidget {
  final String message;
  final int win;

  const _Marquee({required this.message, required this.win});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: win > 0 ? _goldLight : _gold.withValues(alpha: 0.35),
        ),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: win > 0 ? _goldLight : const Color(0xFFCFC3A2),
          fontSize: 13,
          height: 1.4,
          fontFamily: 'serif',
        ),
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  final String label;
  final String value;

  const _Counter({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: Color(0xFF8A7A52),
            fontSize: 10,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: _goldLight,
            fontSize: 20,
            fontFamily: 'serif',
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _LeverButton extends StatelessWidget {
  final bool busy;
  final bool empty;
  final VoidCallback onPressed;

  const _LeverButton({
    required this.busy,
    required this.empty,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final label = busy
        ? 'ТИГРЪ В ДВИЖЕНIИ...'
        : empty
            ? 'ВОССТАНОВИТЬ КАССУ'
            : 'ДЕРНУТЬ РЫЧАГЪ';
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton.icon(
        onPressed: busy ? null : onPressed,
        icon: Icon(busy ? Icons.hourglass_top : Icons.sports_martial_arts),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            letterSpacing: 1.5,
            fontFamily: 'serif',
            fontWeight: FontWeight.bold,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _ruin,
          foregroundColor: _goldLight,
          disabledBackgroundColor: const Color(0xFF3A1A1A),
          disabledForegroundColor: const Color(0xFF9A8756),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _gold),
          ),
        ),
      ),
    );
  }
}

class _PayTable extends StatelessWidget {
  const _PayTable();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _gold.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ТАБЛИЦА ВЫПЛАТЪ',
            style: TextStyle(
              color: _gold,
              fontSize: 12,
              letterSpacing: 3,
              fontFamily: 'serif',
            ),
          ),
          const SizedBox(height: 10),
          for (final s in _symbols)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(s.icon, size: 16, color: _goldLight),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.title.replaceAll('\n', ' '),
                      style: const TextStyle(
                        color: Color(0xFFCFC3A2),
                        fontSize: 12,
                        fontFamily: 'serif',
                      ),
                    ),
                  ),
                  Text(
                    'x3 = ${s.payout * 3}',
                    style: const TextStyle(
                      color: _gold,
                      fontSize: 12,
                      fontFamily: 'serif',
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
