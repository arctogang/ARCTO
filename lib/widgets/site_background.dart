import 'package:flutter/material.dart';

import '../models/app_site.dart';
import 'parchment_background.dart';

/// Фон текущей библиотеки: пергамент со звёздной картой для Арктогеи,
/// плиточный фон-обои ":ЛЕНИН:а" для ленинской библиотеки и чёрно-золотой
/// орнамент golovinfond.ru для библиотеки Головина.
class SiteBackground extends StatelessWidget {
  final Widget child;

  const SiteBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSite>(
      valueListenable: SiteController.current,
      builder: (context, site, _) {
        return switch (site) {
          AppSite.arcto => ParchmentBackground(child: child),
          AppSite.lenin => LeninBackground(child: child),
          AppSite.golovin => GolovinBackground(child: child),
          AppSite.rossia3 => Rossia3Background(child: child),
          AppSite.plato => PlatoBackground(child: child),
          AppSite.dugin4pt => DuginBackground(child: child),
          AppSite.nbf => NbfBackground(child: child),
          AppSite.bu3 => Bu3Background(child: child),
          AppSite.elements => ElementsBackground(child: child),
          AppSite.med => MedBackground(child: child),
          AppSite.barsuk => BarsukBackground(child: child),
          AppSite.eown => EownBackground(child: child),
          AppSite.urrealist => UrRealistBackground(child: child),
          AppSite.apmw || AppSite.ft => ColoredBox(
              color: Theme.of(context).colorScheme.surface, child: child),
        };
      },
    );
  }
}

/// Фон «Россия-3» — градиент чёрного и жёлтого без картинок:
/// в архиве этой библиотеки только текст.
class Rossia3Background extends StatelessWidget {
  final Widget child;

  const Rossia3Background({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = isDark
        ? const [Color(0xFF0C0C0C), Color(0xFF1A1508)]
        : const [Color(0xFFF7EFD6), Color(0xFFE8DCB4)];

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Фон «Черного фронта»: сплошной чёрный, как у schwarz-front.ru;
/// в светлой теме — белая колонка текста nbf.org.ru.
class NbfBackground extends StatelessWidget {
  final Widget child;

  const NbfBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: isDark ? Colors.black : const Color(0xFFFFF5F5),
          ),
        ),
        child,
      ],
    );
  }
}

/// Фон книги: серая тиснёная бумага обложки.
class DuginBackground extends StatelessWidget {
  final Widget child;

  const DuginBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = isDark
        ? const [Color(0xFF232220), Color(0xFF111110)]
        : const [Color(0xFFCAC8C1), Color(0xFFABA9A2)];

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Фон «Платона» — тёплая античная палитра в духе новой карточки библиотеки.
class PlatoBackground extends StatelessWidget {
  final Widget child;

  const PlatoBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = isDark
        ? const [Color(0xFF211B16), Color(0xFF12100D)]
        : const [Color(0xFFF5E9C8), Color(0xFFE1D5B5)];

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Обои :ЛЕНИН:а — та же плитка lenin-baba.gif, что и на сайте,
/// приглушённая слоем цвета фона, чтобы текст читался.
class LeninBackground extends StatelessWidget {
  final Widget child;

  const LeninBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final veil = isDark
        ? const Color(0xFF14141C).withValues(alpha: 0.88)
        : const Color(0xFFEFEFEF).withValues(alpha: 0.82);

    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/lenin_ui/lenin-baba.gif.webp',
            repeat: ImageRepeat.repeat,
            alignment: Alignment.topLeft,
          ),
        ),
        Positioned.fill(child: ColoredBox(color: veil)),
        child,
      ],
    );
  }
}

/// Фон библиотеки Головина — тот же тёмный орнамент bg-golovin.jpg,
/// что тянется по краям сайта, приглушённый чёрной вуалью.
class GolovinBackground extends StatelessWidget {
  final Widget child;

  const GolovinBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final veil = isDark
        ? const Color(0xFF120D06).withValues(alpha: 0.86)
        : const Color(0xFFF6E3B0).withValues(alpha: 0.92);

    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/golovin_ui/bg-golovin.jpg.webp',
            repeat: ImageRepeat.repeat,
            alignment: Alignment.topLeft,
          ),
        ),
        Positioned.fill(child: ColoredBox(color: veil)),
        child,
      ],
    );
  }
}

/// Фон «Боевого устава»: тёмно-красный переплёт или светлая бумага.
class Bu3Background extends StatelessWidget {
  final Widget child;

  const Bu3Background({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: isDark ? const Color(0xFF1E0405) : const Color(0xFFF7EEDD),
          ),
        ),
        child,
      ],
    );
  }
}

/// Фон «Элементов»: чёрная обложка сайта с «глазами» со входной страницы;
/// в светлой теме — бумага с бордовой каймой страниц номеров.
class ElementsBackground extends StatelessWidget {
  final Widget child;

  const ElementsBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? const [Color(0xFF000000), Color(0xFF140707)]
                    : const [Color(0xFFF6EEDC), Color(0xFFE9D6C0)],
              ),
            ),
          ),
        ),
        if (isDark)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Opacity(
              opacity: 0.16,
              child: Image(
                image: AssetImage('assets/images/elements_ui/eyes.webp'),
                fit: BoxFit.fitWidth,
              ),
            ),
          ),
        child,
      ],
    );
  }
}

/// Фон «Евразийского движения»: серо-голубые поля med.org.ru,
/// в тёмной теме — ночной синий.
class MedBackground extends StatelessWidget {
  final Widget child;

  const MedBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF071A2C), Color(0xFF03101C)]
              : const [Color(0xFFEEF1F6), Color(0xFFD5DCE8)],
        ),
      ),
      child: child,
    );
  }
}

/// Фон «Барсука»: белая страница с травяной полосой внизу.
class BarsukBackground extends StatelessWidget {
  final Widget child;

  const BarsukBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF16130E), Color(0xFF0F1A0C)]
              : const [Color(0xFFFFFDF6), Color(0xFFEAF4DC)],
        ),
      ),
      child: child,
    );
  }
}

/// Фон EOWN: белая газетная страница, в тёмной теме — чёрно-красный.
class EownBackground extends StatelessWidget {
  final Widget child;

  const EownBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF0A0000), Color(0xFF2A0000)]
              : const [Color(0xFFFFFFFF), Color(0xFFF3E9E9)],
        ),
      ),
      child: child,
    );
  }
}

/// Фон «Ур-Реалиста»: лавандовый #AA99DD, в тёмной теме — фиолетовая ночь.
class UrRealistBackground extends StatelessWidget {
  final Widget child;

  const UrRealistBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF17122B), Color(0xFF0D0A1A)]
              : const [Color(0xFFE6E0F5), Color(0xFFC9BEEA)],
        ),
      ),
      child: child,
    );
  }
}
