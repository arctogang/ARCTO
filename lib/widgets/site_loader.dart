import 'package:flutter/material.dart';

import '../models/app_site.dart';
import 'ouroboros_loader.dart';

/// Индикатор загрузки текущей библиотеки: уроборос у Арктогеи,
/// вращающийся значок :ЛЕНИН:а у ленинской и алхимическая миниатюра
/// Splendor Solis у библиотеки Головина.
class SiteLoader extends StatelessWidget {
  final double size;

  const SiteLoader({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSite>(
      valueListenable: SiteController.current,
      builder: (context, site, _) {
        return switch (site) {
          AppSite.arcto => OuroborosLoader(size: size),
          AppSite.lenin => _LeninLoader(size: size),
          AppSite.golovin => _SpinningImageLoader(
              size: size, asset: 'assets/images/golovin_ui/splendor.jpg'),
          AppSite.rossia3 => _Rossia3Loader(size: size),
          AppSite.plato => _PlatoLoader(size: size),
          AppSite.dugin4pt ||
          AppSite.apmw ||
          AppSite.ft =>
            _DuginLoader(size: size),
          AppSite.nbf => _SpinningImageLoader(
              size: size, asset: 'assets/images/nbf_ui/nbf_logo.gif'),
          AppSite.bu3 => _SpinningImageLoader(
              size: size, asset: 'assets/images/bu3_ui/emblem.png'),
          AppSite.elements => _SpinningImageLoader(
              size: size, asset: 'assets/images/elements_ui/zombicon.webp'),
          AppSite.med => _SpinningImageLoader(
              size: size, asset: 'assets/images/med_ui/star.png'),
          AppSite.barsuk => _SpinningImageLoader(
              size: size, asset: 'assets/images/barsuk_ui/badger.png'),
          AppSite.eown => _SpinningImageLoader(
              size: size, asset: 'assets/images/eown_ui/icon.png'),
          AppSite.urrealist => _SpinningImageLoader(
              size: size, asset: 'assets/images/urrealist_ui/logo.png'),
        };
      },
    );
  }
}

/// Лоадер книг Дугина: кольцо с иконкой книги.
class _DuginLoader extends StatelessWidget {
  final double size;

  const _DuginLoader({required this.size});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            strokeWidth: 3,
            color: scheme.primary,
            backgroundColor: scheme.primary.withValues(alpha: 0.15),
          ),
          Icon(
            Icons.menu_book,
            size: size * 0.4,
            color: scheme.primary,
          ),
        ],
      ),
    );
  }
}

/// Лоадер «Платона»: кольцо с буквой Φ, без картинок.
class _PlatoLoader extends StatelessWidget {
  final double size;

  const _PlatoLoader({required this.size});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            strokeWidth: 2,
            color: scheme.primary,
            backgroundColor: scheme.primary.withValues(alpha: 0.15),
          ),
          Text(
            'Φ',
            style: TextStyle(
              fontSize: size * 0.4,
              fontFamily: 'serif',
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Текстовый лоадер «Россия-3»: кольцо в цветах сайта, без картинок.
class _Rossia3Loader extends StatelessWidget {
  final double size;

  const _Rossia3Loader({required this.size});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            strokeWidth: 3,
            color: scheme.primary,
            backgroundColor: scheme.primary.withValues(alpha: 0.2),
          ),
          Text(
            '3',
            style: TextStyle(
              fontSize: size * 0.4,
              fontWeight: FontWeight.bold,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _LeninLoader extends StatelessWidget {
  final double size;

  const _LeninLoader({required this.size});

  @override
  Widget build(BuildContext context) => _SpinningImageLoader(
        size: size,
        asset: 'assets/images/lenin_ui/leni-small.gif',
      );
}

class _SpinningImageLoader extends StatefulWidget {
  final double size;
  final String asset;

  const _SpinningImageLoader({required this.size, required this.asset});

  @override
  State<_SpinningImageLoader> createState() => _SpinningImageLoaderState();
}

class _SpinningImageLoaderState extends State<_SpinningImageLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: ClipOval(
        child: Image.asset(
          widget.asset,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
