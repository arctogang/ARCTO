import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/app_site.dart';
import '../widgets/theme_toggle_button.dart';
import '../widgets/glass_panel.dart';
import '../theme/interface_style.dart';
import 'user_libraries_screen.dart';

/// Вкладка "Сайты": выбор библиотеки. Нажатие переключает и тексты,
/// и всё оформление приложения на стиль выбранного сайта.
class SitesScreen extends StatefulWidget {
  final ValueChanged<AppSite> onSiteSelected;

  const SitesScreen({super.key, required this.onSiteSelected});

  @override
  State<SitesScreen> createState() => _SitesScreenState();
}

class _SitesScreenState extends State<SitesScreen> {
  final Map<AppSite, int> _counts = {};

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    final values = await Future.wait(
      AppSite.values.map(DatabaseHelper.instance.countArticles),
    );
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < AppSite.values.length; i++) {
        _counts[AppSite.values[i]] = values[i];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 44,
        automaticallyImplyLeading: false,
        actionsIconTheme: IconThemeData(color: scheme.primary),
        actions: const [ThemeToggleButton()],
      ),
      body: ValueListenableBuilder<AppSite>(
        valueListenable: SiteController.current,
        builder: (context, current, _) {
          return ListView(
            padding:
                EdgeInsets.fromLTRB(16, 16, 16, usesGlass(context) ? 116 : 16),
            children: [
              Text(
                'Выберите библиотеку',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Вместе с текстами меняется и оформление приложения.',
                style: TextStyle(fontSize: 12, color: scheme.outline),
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.library_books),
                  title: const Text('Мои библиотеки'),
                  subtitle: const Text('Свои книги EPUB, FB2 и библиотеки ZIP'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const UserLibrariesScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (final site in SiteController.visibleSites)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _SiteCard(
                    site: site,
                    selected: site == current,
                    count: _counts[site],
                    onTap: () => widget.onSiteSelected(site),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SiteCard extends StatelessWidget {
  final AppSite site;
  final bool selected;
  final int? count;
  final VoidCallback onTap;

  const _SiteCard({
    required this.site,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(usesGlass(context) ? 24 : 16);
    final thumbnail = switch (site) {
      AppSite.arcto => 'assets/images/sources/arcto-ru.jpg.webp',
      AppSite.lenin => 'assets/images/lenin_ui/leni-small.gif',
      AppSite.golovin => 'assets/images/golovin_ui/EVG-header2.jpg.webp',
      AppSite.rossia3 => 'assets/images/library_covers/rossia3_cover.webp',
      AppSite.plato => 'assets/images/library_covers/plato_cover.webp',
      AppSite.dugin4pt => 'assets/images/library_covers/dugin4pt_cover.webp',
      AppSite.nbf => 'assets/images/nbf_ui/flag.jpg',
      AppSite.bu3 => 'assets/images/library_covers/bu3_cover.png',
      AppSite.elements => 'assets/images/elements_ui/cover9.webp',
      AppSite.med => 'assets/images/med_ui/star.png',
      AppSite.barsuk => 'assets/images/barsuk_ui/badger.png',
      AppSite.eown => 'assets/images/eown_ui/icon.png',
      AppSite.urrealist => 'assets/images/urrealist_ui/logo.png',
      AppSite.apmw => 'assets/images/apmw/3-17-0.webp',
      AppSite.ft => 'assets/images/ft/cover.jpg',
    };
    final pixelRatio = MediaQuery.of(context).devicePixelRatio;
    final thumbnailCacheWidth =
        (56 * pixelRatio).round().clamp(72, 320).toInt();

    return InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: GlassPanel(
          blur: false,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: usesGlass(context)
                  ? Colors.transparent
                  : scheme.surface.withValues(alpha: selected ? 0.98 : 0.86),
              borderRadius: radius,
              border: usesGlass(context)
                  ? null
                  : Border.all(
                      color: selected ? scheme.primary : scheme.outline,
                      width: selected ? 2 : 1,
                    ),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius:
                      BorderRadius.circular(site == AppSite.ft ? 2 : 14),
                  child: Image.asset(
                    thumbnail,
                    width: site == AppSite.ft ? 37 : 56,
                    height: 56,
                    fit: BoxFit.cover,
                    cacheWidth: thumbnailCacheWidth,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        site.title,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        site.subtitle,
                        style: TextStyle(fontSize: 12, color: scheme.outline),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        count == null
                            ? site.sourceUrl
                            : '${count!} текстов · ${site.sourceUrl}',
                        style: TextStyle(fontSize: 11, color: scheme.primary),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle, color: scheme.primary)
                else
                  Icon(Icons.chevron_right, color: scheme.outline),
              ],
            ),
          )),
    );
  }
}
