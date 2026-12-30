import 'foreign_agent_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_site.dart';

class ArctoAboutDialog extends StatelessWidget {
  final AppSite site;

  const ArctoAboutDialog({super.key, this.site = AppSite.arcto});

  Color get _background => switch (site) {
        AppSite.arcto => const Color(0xFFF7EFDD),
        AppSite.lenin => const Color(0xFFD9D9D9),
        AppSite.golovin => const Color(0xFFFABE32),
        AppSite.rossia3 => const Color(0xFFF2E6C8),
        AppSite.plato => const Color(0xFFF5E9C8),
        AppSite.dugin4pt => const Color(0xFFBDBBB3),
        AppSite.nbf => const Color(0xFF000000),
        AppSite.bu3 => const Color(0xFFA8141C),
        AppSite.elements => const Color(0xFF000000),
        AppSite.med => const Color(0xFF05558E),
        AppSite.barsuk => const Color(0xFFFFFFFF),
        AppSite.eown => const Color(0xFFFF0000),
        AppSite.urrealist => const Color(0xFFAA99DD),
        AppSite.apmw => const Color(0xFF1E1C1A),
        AppSite.ft => const Color(0xFF171612),
      };

  Color get _accent => switch (site) {
        AppSite.arcto => const Color(0xFF6B3F26),
        AppSite.lenin => const Color(0xFF000088),
        AppSite.golovin => const Color(0xFF8A1030),
        AppSite.rossia3 => const Color(0xFF9A0F0F),
        AppSite.plato => const Color(0xFF2F2B1F),
        AppSite.dugin4pt => const Color(0xFF14110F),
        AppSite.nbf => const Color(0xFFFF0000),
        AppSite.bu3 => const Color(0xFFE3C56A),
        AppSite.elements => const Color(0xFFECD00D),
        AppSite.med => const Color(0xFFE3B341),
        AppSite.barsuk => const Color(0xFFE01B1B),
        AppSite.eown => const Color(0xFF000000),
        AppSite.urrealist => const Color(0xFF000088),
        AppSite.apmw => const Color(0xFFE7C986),
        AppSite.ft => const Color(0xFFF9C45B),
      };

  Color get _text => switch (site) {
        AppSite.arcto => const Color(0xFF4A2C17),
        AppSite.lenin => const Color(0xFF101010),
        AppSite.golovin => const Color(0xFF2A1405),
        AppSite.rossia3 => const Color(0xFF1B1710),
        AppSite.plato => const Color(0xFF221D16),
        AppSite.dugin4pt => const Color(0xFF14110F),
        AppSite.nbf => const Color(0xFFFF2A2A),
        AppSite.bu3 => const Color(0xFFF3D98A),
        AppSite.elements => const Color(0xFFCCCCCC),
        AppSite.med => const Color(0xFFFFFFFF),
        AppSite.barsuk => const Color(0xFF1A1A1A),
        AppSite.eown => const Color(0xFF000000),
        AppSite.urrealist => const Color(0xFF14102A),
        AppSite.apmw => const Color(0xFFF9F2E0),
        AppSite.ft => const Color(0xFFFBF3DB),
      };

  String? get _image => switch (site) {
        AppSite.arcto => 'assets/images/about_image.jpg.webp',
        AppSite.lenin => 'assets/images/lenin_ui/lenind1.gif.webp',
        AppSite.golovin => 'assets/images/golovin_ui/EVG-header2.jpg.webp',
        AppSite.rossia3 => 'assets/images/library_covers/rossia3_cover.webp',
        AppSite.plato => 'assets/images/library_covers/plato_cover.webp',
        AppSite.dugin4pt => 'assets/images/library_covers/dugin4pt_cover.webp',
        AppSite.nbf => 'assets/images/nbf_ui/flag.jpg',
        AppSite.bu3 => 'assets/images/bu3_ui/cover.webp',
        AppSite.elements => 'assets/images/elements_ui/cover9.webp',
        AppSite.med => 'assets/images/med_ui/star.png',
        AppSite.barsuk => 'assets/images/barsuk_ui/logo.png',
        AppSite.eown => 'assets/images/eown_ui/icon.png',
        AppSite.urrealist => 'assets/images/urrealist_ui/logo.png',
        AppSite.apmw => 'assets/images/apmw/3-17-0.webp',
        AppSite.ft => 'assets/images/ft/cover.jpg',
      };

  String get _headline => switch (site) {
        AppSite.arcto => 'made by A.G.D. GANG',
        AppSite.lenin => ':ЛЕНИН: offline',
        AppSite.golovin => 'Евгений ГОЛОВИН offline',
        AppSite.rossia3 => 'РОССИЯ-3 offline (архив 2020)',
        AppSite.plato => 'ПЛАТОН offline · билингва',
        AppSite.dugin4pt => 'ЧЕТВЕРТАЯ ПОЛИТИЧЕСКАЯ ТЕОРИЯ offline',
        AppSite.nbf => 'ЧЕРНЫЙ ФРОНТ offline · nbf.org.ru + schwarz-front.ru',
        AppSite.bu3 => 'БОЕВОЙ УСТАВ offline · часть 3 (2005)',
        AppSite.elements => 'ЭЛЕМЕНТЫ offline · elements.lenin.ru',
        AppSite.med => 'ЕВРАЗИЙСКОЕ ДВИЖЕНИЕ offline · med.org.ru',
        AppSite.barsuk => 'БАРСУК offline · barsuk.lenin.ru',
        AppSite.eown =>
          'END OF THE WORLD NEWS offline · imperium.lenin.ru/EOWN',
        AppSite.urrealist =>
          'УР-РЕАЛИСТ offline · imperium.lenin.ru/UR-REALIST',
        AppSite.apmw => 'Against Post-Modern World',
        AppSite.ft => 'Философия традиционализма',
      };

  @override
  Widget build(BuildContext context) {
    final sourceUrl = site.sourceUrl;
    final image = _image;

    return Dialog(
      backgroundColor: _background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _accent, width: 1.5),
      ),
      child: SingleChildScrollView(
          child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(site == AppSite.ft ? 2 : 20),
              child: Image.asset(
                image!,
                width: site == AppSite.ft ? 57 : 88,
                height: 88,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _headline,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: _text,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              site == AppSite.ft
                  ? 'Александр Дугин. Москва, 2002. Курс «Нового Университета», 15 лекций и два приложения. Текст и иллюстрации по печатному изданию. При первом открытии избранное и прогресс переносятся из Арктогеи.'
                  : site == AppSite.apmw
                      ? 'Звенигород, 15–16 октября 2011 года. Материалы конференции опубликованы в альманахе «Традиция» № 3 и 4. Москва, 2012. Под редакцией А. Г. Дугина. Редактор-составитель — Н. Сперанская.'
                      : 'Все тексты и материалы в этом разделе взяты с сайта',
              textAlign: TextAlign.center,
              style: TextStyle(color: _text),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _background.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _accent.withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SelectableText(
                      sourceUrl,
                      style: TextStyle(
                        color: _accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: sourceUrl));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Ссылка скопирована')),
                      );
                    },
                    child: Icon(Icons.copy, size: 18, color: _accent),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Это неофициальное приложение-читалка, созданное для личного '
              'офлайн-чтения. Все права на тексты принадлежат их авторам и '
              'правообладателям.',
              textAlign: TextAlign.center,
              style:
                  TextStyle(fontSize: 12, color: _text.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 16),
            const ForeignAgentNotice(),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: const Color(0xFFF3E9D2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Понятно'),
            ),
          ],
        ),
      )),
    );
  }
}
