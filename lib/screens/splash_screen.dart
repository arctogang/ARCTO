import 'dart:math';

import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/app_site.dart';
import '../widgets/splash_credits.dart';
import 'root_screen.dart';

/// Native Android показывает только короткий пергаментный фон. Как только
/// Flutter готов отрисовать первый кадр, эту поверхность подхватывает уже
/// настоящая анимированная заставка.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const _background = Color(0xFFF7EFDD);
  static const _ink = Color(0xFF4A2C17);
  late final String _producer = chooseProducerCredit(Random());

  // Отдельный controller для входной анимации и отдельный для ухода.
  // Благодаря этому заставка остаётся полностью видимой, если база на
  // конкретном телефоне готовится чуть дольше обычного.
  late final AnimationController _introController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1850),
  );

  late final AnimationController _exitController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  late final Animation<double> _markFade = CurvedAnimation(
    parent: _introController,
    curve: const Interval(0.00, 0.20, curve: Curves.easeOut),
  );

  late final Animation<double> _markScale = Tween<double>(
    begin: 0.28,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.00, 0.48, curve: Curves.easeOutBack),
    ),
  );

  // Поворот хорошо читается визуально и делает заставку именно анимацией,
  // а не сменой двух статичных экранов.
  late final Animation<double> _markTurns = Tween<double>(
    begin: -0.22,
    end: 0.0,
  ).animate(
    CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.00, 0.66, curve: Curves.easeOutCubic),
    ),
  );

  late final Animation<double> _haloFade = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.12, 0.44, curve: Curves.easeOut),
    ),
  );

  late final Animation<double> _haloScale = Tween<double>(
    begin: 0.48,
    end: 1.12,
  ).animate(
    CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.08, 0.60, curve: Curves.easeOutCubic),
    ),
  );

  late final Animation<double> _titleFade = CurvedAnimation(
    parent: _introController,
    curve: const Interval(0.34, 0.66, curve: Curves.easeOut),
  );

  late final Animation<Offset> _titleSlide = Tween<Offset>(
    begin: const Offset(0, 0.42),
    end: Offset.zero,
  ).animate(
    CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.34, 0.68, curve: Curves.easeOutCubic),
    ),
  );

  late final Animation<double> _lineScale = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.50, 0.78, curve: Curves.easeOutCubic),
    ),
  );

  late final Animation<double> _subtitleFade = CurvedAnimation(
    parent: _introController,
    curve: const Interval(0.58, 0.90, curve: Curves.easeOut),
  );

  late final Animation<double> _exitFade = Tween<double>(
    begin: 1.0,
    end: 0.0,
  ).animate(
    CurvedAnimation(parent: _exitController, curve: Curves.easeInOut),
  );

  late final Animation<double> _exitScale = Tween<double>(
    begin: 1.0,
    end: 1.035,
  ).animate(
    CurvedAnimation(parent: _exitController, curve: Curves.easeIn),
  );

  @override
  void initState() {
    super.initState();
    _introController.forward();
    _prepare();
  }

  Future<void> _prepare() async {
    // Не уходим со splash раньше, чем пользователь успеет увидеть всю
    // композицию. База при этом готовится параллельно, а не после анимации.
    final minimumVisibleTime =
        Future<void>.delayed(const Duration(milliseconds: 2850));
    final warmUp =
        DatabaseHelper.instance.prepareSite(SiteController.current.value);

    await Future.wait([minimumVisibleTime, warmUp]);
    if (!mounted) return;

    await _exitController.forward();
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, __, ___) => const RootScreen(),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _introController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final site = SiteController.current.value;

    return Scaffold(
      backgroundColor: _background,
      body: FadeTransition(
        opacity: _exitFade,
        child: ScaleTransition(
          scale: _exitScale,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.08),
                radius: 1.06,
                colors: [
                  Color(0xFFFFFBF2),
                  Color(0xFFF7EFDD),
                  Color(0xFFE4D0AC),
                ],
                stops: [0.0, 0.62, 1.0],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 190,
                      height: 190,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          FadeTransition(
                            opacity: _haloFade,
                            child: ScaleTransition(
                              scale: _haloScale,
                              child: Container(
                                width: 154,
                                height: 154,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _ink.withValues(alpha: 0.13),
                                    width: 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _ink.withValues(alpha: 0.09),
                                      blurRadius: 34,
                                      spreadRadius: 10,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          FadeTransition(
                            opacity: _markFade,
                            child: ScaleTransition(
                              scale: _markScale,
                              child: RotationTransition(
                                turns: _markTurns,
                                child: Image.asset(
                                  'assets/images/ouroboros.webp',
                                  width: 142,
                                  height: 142,
                                  color: _ink,
                                  colorBlendMode: BlendMode.srcIn,
                                  filterQuality: FilterQuality.high,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SlideTransition(
                      position: _titleSlide,
                      child: FadeTransition(
                        opacity: _titleFade,
                        child: Text(
                          site.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 27,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 5.4,
                            color: _ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 11),
                    ScaleTransition(
                      scale: _lineScale,
                      alignment: Alignment.center,
                      child: Container(
                        width: 116,
                        height: 1,
                        color: _ink.withValues(alpha: 0.44),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FadeTransition(
                      opacity: _subtitleFade,
                      child: SplashCredits(producer: _producer),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
