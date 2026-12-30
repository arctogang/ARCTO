import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../db/database_helper.dart';
import '../models/app_site.dart';
import '../models/article.dart';
import '../theme/archive_theme.dart';
import '../widgets/archive/archive_components.dart';
import '../widgets/speech_playback.dart';
import '../widgets/theme_toggle_button.dart';
import 'article_screen.dart';
import 'authors_screen.dart';
import 'favorites_screen.dart';
import 'library_screen.dart';
import 'sites_screen.dart';

class ArchiveShell extends StatefulWidget {
  final int initialIndex;
  const ArchiveShell({super.key, this.initialIndex = 0});
  @override
  State<ArchiveShell> createState() => _ArchiveShellState();
}

class _ArchiveShellState extends State<ArchiveShell> {
  late int _index = widget.initialIndex;
  final Set<int> _visited = {0};
  Article? _recent;
  @override
  void initState() {
    super.initState();
    _visited.add(_index);
    DatabaseHelper.instance.changes.addListener(_load);
    SiteController.current.addListener(_siteChanged);
    _load();
  }

  Future<void> _load() async {
    final recent = await DatabaseHelper.instance.getMostRecentlyOpened();
    if (mounted) setState(() => _recent = recent);
  }

  void _siteChanged() {
    if (mounted) {
      setState(() => _visited
        ..clear()
        ..add(_index));
    }
    _load();
  }

  @override
  void dispose() {
    DatabaseHelper.instance.changes.removeListener(_load);
    SiteController.current.removeListener(_siteChanged);
    super.dispose();
  }

  void _select(int i) => setState(() {
        _index = i;
        _visited.add(i);
      });
  Future<void> _open(Article a) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ArticleScreen(articleId: a.id)));
    if (mounted) _load();
  }

  static const labels = [
    'Статьи',
    'Авторы',
    'Избранное',
    'Библиотеки',
    'Плеер'
  ];
  static const icons = [
    Icons.menu_book_outlined,
    Icons.people_outline,
    Icons.bookmark_outline,
    Icons.library_books_outlined,
    Icons.headphones_outlined
  ];
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 600;
        final pages = <Widget>[
          _visited.contains(0)
              ? LibraryScreen(
                  key: ValueKey(
                      'archive-library-${SiteController.current.value.key}'))
              : const SizedBox(),
          _visited.contains(1)
              ? AuthorsScreen(
                  key: ValueKey(
                      'archive-authors-${SiteController.current.value.key}'))
              : const SizedBox(),
          _visited.contains(2)
              ? FavoritesScreen(
                  key: ValueKey(
                      'archive-favorites-${SiteController.current.value.key}'))
              : const SizedBox(),
          _visited.contains(3)
              ? SitesScreen(onSiteSelected: (site) {
                  SiteController.select(site);
                  _select(0);
                })
              : const SizedBox(),
          _visited.contains(4)
              ? ArchivePlayer(fallback: _recent, onOpen: _open)
              : const SizedBox(),
        ];
        final content = Scaffold(
            body: IndexedStack(index: _index, children: pages),
            bottomNavigationBar:
                Column(mainAxisSize: MainAxisSize.min, children: [
              if (_index != 4) ArchiveMiniPlayer(onOpen: () => _select(4)),
              if (!wide)
                NavigationBar(
                    selectedIndex: _index,
                    onDestinationSelected: _select,
                    animationDuration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : ArchiveTokens.motion,
                    destinations: [
                      for (var i = 0; i < labels.length; i++)
                        NavigationDestination(
                            icon: Icon(icons[i]), label: labels[i])
                    ]),
            ]));
        if (!wide) return content;
        return Row(children: [
          NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: _select,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (var i = 0; i < labels.length; i++)
                  NavigationRailDestination(
                      icon: Icon(icons[i]), label: Text(labels[i]))
              ]),
          const VerticalDivider(width: 1),
          Expanded(child: content),
        ]);
      });
}

class ArchiveMiniPlayer extends StatelessWidget {
  final VoidCallback onOpen;
  const ArchiveMiniPlayer({super.key, required this.onOpen});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: SpeechPlayback.status,
      builder: (context, p, _) {
        if (p['id'] is! int || p['state'] == 'idle') {
          return const SizedBox.shrink();
        }
        final playing = p['state'] == 'playing';
        return Container(
            margin: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Material(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                    onTap: onOpen,
                    leading: const Icon(Icons.headphones_outlined),
                    title: Text(p['title'] as String? ?? 'Озвучка',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        playing
                            ? 'Воспроизведение'
                            : p['state'] == 'paused'
                                ? 'Пауза'
                                : 'Подготовка записи',
                        style: Theme.of(context).textTheme.bodySmall),
                    trailing: IconButton(
                        tooltip: playing ? 'Пауза' : 'Продолжить',
                        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                        onPressed: playing || p['state'] == 'paused'
                            ? () => SpeechPlayback.transport(
                                playing ? 'pause' : 'resume')
                            : null))));
      });
}

class ArchivePlayer extends StatelessWidget {
  final Article? fallback;
  final ValueChanged<Article> onOpen;
  const ArchivePlayer({super.key, this.fallback, required this.onOpen});
  String _time(int ms) =>
      '${ms ~/ 60000}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: const Text('Плеер'),
          automaticallyImplyLeading: false,
          actions: const [ThemeToggleButton()]),
      body: ValueListenableBuilder(
          valueListenable: SpeechPlayback.status,
          builder: (context, p, _) {
            final loaded = p['id'] is int && p['state'] != 'idle';
            final playing = p['state'] == 'playing';
            final duration = (p['duration'] as num?)?.toInt() ?? 0;
            final position = ((p['position'] as num?)?.toInt() ?? 0)
                .clamp(0, math.max(0, duration))
                .toInt();
            final scheme = Theme.of(context).colorScheme;
            final metadata =
                !loaded || p['id'] == fallback?.id ? fallback : null;
            final portrait = archivePortrait(metadata?.author ?? '');
            return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ArchiveMeta(loaded
                                  ? 'Офлайн / ${playing ? 'воспроизведение' : p['state'] == 'paused' ? 'пауза' : 'подготовка'}'
                                  : 'Озвучка на устройстве'),
                              const SizedBox(height: 28),
                              Center(
                                  child: SizedBox.square(
                                      dimension: 250,
                                      child: Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            Positioned.fill(
                                                child: CustomPaint(
                                                    painter: _RingPainter(
                                                        duration > 0
                                                            ? position /
                                                                duration
                                                            : 0,
                                                        scheme.onSurface,
                                                        scheme.outlineVariant,
                                                        ArchiveTokens.signal(
                                                            context)))),
                                            ClipOval(
                                                child: SizedBox.square(
                                                    dimension: 200,
                                                    child: ArchiveImage(
                                                        asset: portrait,
                                                        name:
                                                            fallback?.author ??
                                                                'Аудио'))),
                                          ]))),
                              const SizedBox(height: 28),
                              if (metadata?.author.isNotEmpty == true)
                                Text(metadata!.author,
                                    textAlign: TextAlign.center,
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                              const SizedBox(height: 8),
                              Text(
                                  loaded
                                      ? (p['title'] as String? ?? 'Озвучка')
                                      : fallback?.title ?? 'Ваш архив звучит.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall),
                              const SizedBox(height: 24),
                              if (loaded) ...[
                                if (duration > 0) ...[
                                  Slider(
                                      value: position.toDouble(),
                                      max: duration.toDouble(),
                                      semanticFormatterCallback: (v) =>
                                          _time(v.round()),
                                      onChanged: p['state'] == 'saving'
                                          ? null
                                          : (v) => SpeechPlayback.transport(
                                              'seek', v.round())),
                                  Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(_time(position),
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall),
                                        Text(_time(duration),
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall)
                                      ]),
                                ] else
                                  Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12),
                                      child: Text(
                                          p['state'] == 'saving'
                                              ? 'Подготовка записи'
                                              : 'Потоковая озвучка · длительность неизвестна',
                                          textAlign: TextAlign.center)),
                                const SizedBox(height: 20),
                                Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      IconButton(
                                          tooltip: 'Назад на 15 секунд',
                                          icon: const Text('−15',
                                              style: TextStyle(
                                                  fontFamily: 'IBM Plex Mono',
                                                  fontSize: 16)),
                                          onPressed: duration > 0
                                              ? () => SpeechPlayback.transport(
                                                  'seek',
                                                  (position - 15000)
                                                      .clamp(0, duration))
                                              : null),
                                      const SizedBox(width: 20),
                                      SizedBox.square(
                                          dimension: 72,
                                          child: IconButton.filled(
                                              tooltip: playing
                                                  ? 'Пауза'
                                                  : 'Продолжить',
                                              iconSize: 32,
                                              onPressed: playing ||
                                                      p['state'] == 'paused'
                                                  ? () =>
                                                      SpeechPlayback.transport(
                                                          playing
                                                              ? 'pause'
                                                              : 'resume')
                                                  : null,
                                              icon: Icon(playing
                                                  ? Icons.pause
                                                  : Icons.play_arrow))),
                                      const SizedBox(width: 20),
                                      IconButton(
                                          tooltip: 'Вперёд на 15 секунд',
                                          icon: const Text('+15',
                                              style: TextStyle(
                                                  fontFamily: 'IBM Plex Mono',
                                                  fontSize: 16)),
                                          onPressed: duration > 0
                                              ? () => SpeechPlayback.transport(
                                                  'seek',
                                                  (position + 15000)
                                                      .clamp(0, duration))
                                              : null),
                                    ]),
                                const SizedBox(height: 20),
                                TextButton.icon(
                                    onPressed: () =>
                                        SpeechPlayback.transport('stop'),
                                    icon: const Icon(Icons.stop),
                                    label: const Text('Остановить')),
                              ] else ...[
                                Text(
                                    'Откройте статью и нажмите «Слушать». Голос работает локально после установки пакета.',
                                    textAlign: TextAlign.center,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium),
                                if (fallback != null) ...[
                                  const SizedBox(height: 24),
                                  FilledButton.icon(
                                      onPressed: () => onOpen(fallback!),
                                      icon:
                                          const Icon(Icons.menu_book_outlined),
                                      label: const Text('Открыть статью'))
                                ],
                              ],
                              const SizedBox(height: 24),
                              const Center(
                                  child: ArchiveMeta(
                                      'Исходный текст / без пересказа')),
                            ]))));
          }));
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color foreground, muted, signal;
  _RingPainter(this.progress, this.foreground, this.muted, this.signal);
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 5;
    for (var i = 0; i < 60; i++) {
      final active = (progress.clamp(0, 1) * 59).round();
      final angle = i / 60 * math.pi * 2 - math.pi / 2;
      canvas.drawCircle(
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius),
          i == active && progress > 0 ? 4 : 2,
          Paint()
            ..color = i == active && progress > 0
                ? signal
                : i < active
                    ? foreground
                    : muted);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.foreground != foreground ||
      old.muted != muted ||
      old.signal != signal;
}
