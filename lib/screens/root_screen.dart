import 'package:flutter/material.dart';

import '../models/app_site.dart';
import '../theme/interface_style.dart';
import '../widgets/liquid_navigation_bar.dart';
import '../widgets/about_dialog.dart';
import '../widgets/site_background.dart';
import '../widgets/glass_panel.dart';
import '../widgets/speech_playback.dart';
import 'article_screen.dart';
import 'authors_screen.dart';
import 'favorites_screen.dart';
import 'library_screen.dart';
import 'sites_screen.dart';

class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  int _index = 0;
  final Set<int> _visited = <int>{0};

  @override
  void initState() {
    super.initState();
    SpeechPlayback.connect();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => ArctoAboutDialog(site: SiteController.current.value),
      );
    });
  }

  void _selectSite(AppSite site) {
    SiteController.select(site);
    setState(() {
      _index = 0;
      // При смене библиотеки не создаём невидимые вкладки заранее.
      _visited
        ..clear()
        ..add(0);
    });
  }

  void _selectTab(int index) {
    setState(() {
      _index = index;
      _visited.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSite>(
      valueListenable: SiteController.current,
      builder: (context, site, _) {
        // IndexedStack сохраняет состояние уже открытых вкладок, а SizedBox
        // не создаёт тяжёлые экраны и запросы к БД до первого посещения.
        final screens = <Widget>[
          _visited.contains(0)
              ? LibraryScreen(key: ValueKey('library-${site.key}'))
              : const SizedBox.shrink(),
          _visited.contains(1)
              ? AuthorsScreen(key: ValueKey('authors-${site.key}'))
              : const SizedBox.shrink(),
          _visited.contains(2)
              ? FavoritesScreen(key: ValueKey('favorites-${site.key}'))
              : const SizedBox.shrink(),
          _visited.contains(3)
              ? SitesScreen(
                  key: const ValueKey('sites'),
                  onSiteSelected: _selectSite,
                )
              : const SizedBox.shrink(),
        ];

        return SiteBackground(
            child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: usesGlass(context),
          body: IndexedStack(index: _index, children: screens),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _SpeechMiniPlayer(),
              usesGlass(context)
                  ? LiquidNavigationBar(
                      selectedIndex: _index, onSelected: _selectTab)
                  : Padding(
                      padding: usesGlass(context)
                          ? const EdgeInsets.fromLTRB(12, 8, 12, 12)
                          : EdgeInsets.zero,
                      child: NavigationBar(
                        selectedIndex: _index,
                        onDestinationSelected: _selectTab,
                        destinations: const [
                          NavigationDestination(
                            icon: Icon(Icons.menu_book),
                            label: 'Библиотека',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.people),
                            label: 'Авторы',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.bookmark),
                            label: 'Избранное',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.swap_horiz),
                            label: 'Сайты',
                          ),
                        ],
                      )),
            ],
          ),
        ));
      },
    );
  }
}

class _SpeechMiniPlayer extends StatelessWidget {
  const _SpeechMiniPlayer();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: SpeechPlayback.status,
      builder: (context, value, _) {
        final id = value['id'];
        final state = value['state'];
        if (id is! int || state == 'idle') return const SizedBox.shrink();
        final paused = state == 'paused';
        final saving = state == 'saving';
        final row = Row(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Icon(Icons.headphones),
            ),
            Expanded(
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ArticleScreen(articleId: id),
                )),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value['title'] as String? ?? 'Озвучка',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (saving || state == 'loading')
                        Text(saving ? 'Подготовка записи' : 'Загрузка озвучки',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall),
                    ],
                  ),
                ),
              ),
            ),
            SpeechSpeedButton(status: value),
            if (!saving)
              IconButton(
                tooltip: paused ? 'Продолжить озвучку' : 'Пауза озвучки',
                onPressed: () =>
                    SpeechPlayback.transport(paused ? 'resume' : 'pause'),
                icon: Icon(paused ? Icons.play_arrow : Icons.pause),
              ),
            IconButton(
              tooltip: 'Остановить озвучку',
              onPressed: () => SpeechPlayback.transport('stop'),
              icon: const Icon(Icons.stop),
            ),
          ],
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: usesGlass(context)
              ? GlassPanel(radius: 24, child: row)
              : Material(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                  child: row,
                ),
        );
      },
    );
  }
}
