import '../models/foreign_agent_notice.dart';
import '../widgets/foreign_agent_notice.dart';
import '../widgets/glass_panel.dart';
import '../widgets/collapsing_library_panel.dart';
import '../widgets/liquid_category_strip.dart';
import '../theme/interface_style.dart';
import 'dart:async';
import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/app_site.dart';
import '../models/article.dart';
import '../models/article_sort.dart';
import '../models/startup_shuffle.dart';
import '../models/secret_code.dart';
import '../widgets/article_tile.dart';
import '../widgets/about_dialog.dart';
import '../widgets/arcto_header.dart';
import '../widgets/apmw_header.dart';
import '../widgets/ft_header.dart';
import '../widgets/golovin_header.dart';
import '../widgets/dugin_header.dart';
import '../widgets/plato_header.dart';
import '../widgets/rossia3_header.dart';
import '../widgets/lenin_header.dart';
import '../widgets/nbf_header.dart';
import '../widgets/bu3_header.dart';
import '../widgets/elements_header.dart';
import '../widgets/med_header.dart';
import '../widgets/lenin2_headers.dart';
import '../widgets/sort_button.dart';
import '../widgets/theme_toggle_button.dart';
import '../widgets/site_loader.dart';
import 'article_screen.dart';
import 'casino_screen.dart';

// Фиксированный список разделов сайта — независимо от того, что ещё
// встречается в поле source у отдельных статей.
const List<String> _sourceCategories = [
  'Ацефал',
  'Русская Вещь',
  'Милый Ангел',
  'Элементы',
  'Вторжение',
  'Тамплиеры Пролетариата',
  'Консервативная Революция',
  'Абсолютная Родина',
  'Сны Гипериона',
  'FAQ',
  'Другое',
];

const Map<String, String> _sourceIcons = {
  'Ацефал': 'assets/images/sources/acefal.jpg.webp',
  'Русская Вещь': 'assets/images/sources/russkaya-vesch.png.webp',
  'Милый Ангел': 'assets/images/sources/mily-angel.jpg.webp',
  'Элементы': 'assets/images/sources/elementy.jpg.webp',
  'Вторжение': 'assets/images/sources/vtorzhenie.gif',
  'Тамплиеры Пролетариата':
      'assets/images/sources/tampliery-proletariata3.png.webp',
  'Консервативная Революция': 'assets/images/sources/rev.webp',
  'Абсолютная Родина': 'assets/images/sources/absolut.webp',
  'Сны Гипериона': 'assets/images/sources/sny.jpg.webp',
  'FAQ': 'assets/images/sources/faq.jpg.webp',
  'Другое': 'assets/images/sources/arcto-ru.jpg.webp',
};

// Один чип может соответствовать нескольким реальным значениям поля
// source в базе — например, "Абсолютная Родина" объединяет подразделы
// "Метафизика Благой Вести" и "Пути Абсолюта".
const Map<String, List<String>> _categorySourceValues = {
  'Ацефал': ['Ацефал'],
  'Русская Вещь': ['Русская Вещь'],
  'Милый Ангел': ['Милый Ангел'],
  'Элементы': ['Элементы'],
  'Вторжение': ['Вторжение'],
  'Тамплиеры Пролетариата': ['Тамплиеры Пролетариата'],
  'Консервативная Революция': ['Консервативная Революция'],
  'Абсолютная Родина': [
    'Абсолютная Родина',
    'Метафизика Благой Вести',
    'Пути Абсолюта',
  ],
  'Сны Гипериона': ['Сны Гипериона'],
  'FAQ': ['FAQ'],
};

enum _AgdFilterMode { none, onlyAgd, excludeAgd }

class _AgdAction {
  final String label;
  final _AgdFilterMode appliesMode;
  const _AgdAction(this.label, this.appliesMode);
}

const _agdCycle = [
  _AgdAction('АГД', _AgdFilterMode.onlyAgd),
  _AgdAction('ВСЕ', _AgdFilterMode.none),
  _AgdAction('НЕ АГД', _AgdFilterMode.excludeAgd),
];

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<Article> _baseArticles = [];
  List<Article> _articles = [];
  bool _loading = true;
  String _query = '';

  final Set<String> _selectedSources = {};

  /// Разделы для чипов: у Арктогеи фиксированный список журналов,
  /// у :ЛЕНИН:а — выпуски, которые реально есть в базе.
  List<String> _sourceChips = const [];

  _AgdFilterMode _agdMode = _AgdFilterMode.none;
  int _agdActionIndex = 0;

  AppSite get _site => SiteController.current.value;

  static final Set<String> _allKnownSourceValues =
      _categorySourceValues.values.expand((v) => v).toSet();

  @override
  void initState() {
    super.initState();
    DatabaseHelper.instance.changes.addListener(_refreshProgress);
    SortController.order.addListener(_resort);
    StartupShuffle.active.addListener(_resort);
    _loadSourceChips();
    _load();
  }

  Future<void> _loadSourceChips() async {
    if (_site == AppSite.arcto) {
      setState(() => _sourceChips = _sourceCategories);
      return;
    }
    final sources = await DatabaseHelper.instance.getSources(_site);
    if (_site != AppSite.apmw) sources.sort(_compareIssues);
    if (!mounted) return;
    setState(() => _sourceChips = sources);
  }

  /// "Выпуск 2" должен идти перед "Выпуск 10", а не по алфавиту.
  static int _compareIssues(String a, String b) {
    final na = int.tryParse(RegExp(r'\d+').firstMatch(a)?.group(0) ?? '');
    final nb = int.tryParse(RegExp(r'\d+').firstMatch(b)?.group(0) ?? '');
    if (na != null && nb != null) return na.compareTo(nb);
    if (na != null) return -1;
    if (nb != null) return 1;
    return a.compareTo(b);
  }

  void _refreshProgress() {
    if (mounted) _load();
  }

  void _resort() {
    if (mounted) setState(() => _articles = _applyFilters(_baseArticles));
  }

  Future<void> _load() async {
    // Keep the list visible while its saved progress refreshes.
    final result = _query.isEmpty
        ? await DatabaseHelper.instance.getAllArticles(_site)
        : await DatabaseHelper.instance.search(_site, _query);
    if (!mounted) return;
    setState(() {
      _baseArticles = result;
      _articles = _applyFilters(result);
      _loading = false;
    });
  }

  // Поле source у некоторых статей содержит несколько разделов через
  // запятую или слэш ("Ацефал,Вторжение", "Пути Абсолюта / Милый Ангел").
  List<String> _sourceTokens(Article a) => a.source
      .split(RegExp(r'[,/]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  bool _matchesSelectedSource(Article a, String selectedCategory) {
    if (_site != AppSite.arcto) return a.source == selectedCategory;
    final tokens = _sourceTokens(a);
    if (selectedCategory == 'Другое') {
      return tokens.isEmpty || !tokens.any(_allKnownSourceValues.contains);
    }
    final values =
        _categorySourceValues[selectedCategory] ?? [selectedCategory];
    return tokens.any(values.contains);
  }

  List<Article> _applyFilters(List<Article> base) {
    var list = base;
    if (_selectedSources.isNotEmpty) {
      list = list
          .where(
              (a) => _selectedSources.any((s) => _matchesSelectedSource(a, s)))
          .toList();
    }
    switch (_agdMode) {
      case _AgdFilterMode.onlyAgd:
        list = list
            .where((a) => a.author.toLowerCase().contains('дугин'))
            .toList();
        break;
      case _AgdFilterMode.excludeAgd:
        list = list
            .where((a) => !a.author.toLowerCase().contains('дугин'))
            .toList();
        break;
      case _AgdFilterMode.none:
        break;
    }
    return StartupShuffle.active.value
        ? StartupShuffle.arrange(list)
        : sortArticles(list, SortController.order.value);
  }

  Future<void> _openArticle(Article article) => _openById(article.id);

  Future<void> _openById(int id) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ArticleScreen(articleId: id)),
    );
    if (mounted) _load();
  }

  void _toggleSource(String source) {
    setState(() {
      if (_selectedSources.contains(source)) {
        _selectedSources.remove(source);
      } else {
        _selectedSources.add(source);
      }
      _articles = _applyFilters(_baseArticles);
    });
  }

  void _cycleAgd() {
    setState(() {
      _agdMode = _agdCycle[_agdActionIndex].appliesMode;
      _agdActionIndex = (_agdActionIndex + 1) % _agdCycle.length;
      _articles = _applyFilters(_baseArticles);
    });
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    if (isCasinoCode(value)) {
      _openCasino();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _query = value.trim();
      _load();
    });
  }

  Future<void> _openCasino() async {
    _searchController.clear();
    _query = '';
    FocusScope.of(context).unfocus();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CasinoScreen()),
    );
    if (mounted) _load();
  }

  Future<void> _openRandomArticle() async {
    final article = await DatabaseHelper.instance.getRandomArticle(_site);
    if (article == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ArticleScreen(articleId: article.id),
      ),
    );
    _load();
  }

  @override
  void dispose() {
    StartupShuffle.active.removeListener(_resort);
    DatabaseHelper.instance.changes.removeListener(_refreshProgress);
    SortController.order.removeListener(_resort);
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final glass = usesGlass(context);
    final actions = <Widget>[
      const SortButton(libraryFeed: true),
      const ThemeToggleButton(),
      IconButton(
        tooltip: 'Случайная статья',
        icon: const Icon(Icons.casino),
        onPressed: _openRandomArticle,
      ),
      IconButton(
        tooltip: 'Об источнике',
        icon: const Icon(Icons.info_outline),
        onPressed: () => showDialog(
          context: context,
          builder: (_) => ArctoAboutDialog(site: _site),
        ),
      ),
    ];

    final header = switch (_site) {
      AppSite.arcto => const ArctoHeader(),
      AppSite.lenin => const LeninHeader(),
      AppSite.golovin => const GolovinHeader(),
      AppSite.rossia3 => const Rossia3Header(),
      AppSite.plato => const PlatoHeader(),
      AppSite.dugin4pt => const DuginHeader(),
      AppSite.nbf => const NbfHeader(),
      AppSite.bu3 => const Bu3Header(),
      AppSite.elements => const ElementsHeader(),
      AppSite.med => const MedHeader(),
      AppSite.barsuk => const BarsukHeader(),
      AppSite.eown => const EownHeader(),
      AppSite.urrealist => const UrRealistHeader(),
      AppSite.ft => FtHeader(onOpenContents: () async {
          await DatabaseHelper.instance.prepareSite(AppSite.ft);
          if (mounted && _site == AppSite.ft) await _openById(1500000);
        }),
      AppSite.apmw => ApmwHeader(onOpenGuide: () async {
          await DatabaseHelper.instance.prepareSite(AppSite.apmw);
          if (mounted && _site == AppSite.apmw) await _openById(1400000);
        }),
    };
    final search = TextField(
      controller: _searchController,
      onChanged: _onSearchChanged,
      decoration: InputDecoration(
        hintText: _site == AppSite.ft
            ? 'Поиск по книге'
            : glass
                ? 'Поиск по библиотеке'
                : 'Поиск по названию, автору, тексту...',
        prefixIcon: const Icon(Icons.search),
        filled: glass ? false : null,
        border: glass
            ? InputBorder.none
            : OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
        enabledBorder: glass ? InputBorder.none : null,
        focusedBorder: glass ? InputBorder.none : null,
        contentPadding: glass ? const EdgeInsets.symmetric(vertical: 15) : null,
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _searchController,
          builder: (_, value, __) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Очистить поиск',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _searchController.clear();
                    _onSearchChanged('');
                  },
                ),
        ),
        isDense: true,
      ),
    );
    final categories = LiquidCategoryStrip(items: [
      for (final source in _sourceChips)
        LiquidCategoryItem(
          id: source,
          label: source,
          iconAsset: _sourceIcons[source],
          selected: _selectedSources.contains(source),
          onTap: () => _toggleSource(source),
        ),
      if (_site == AppSite.arcto)
        LiquidCategoryItem(
          id: '__agd__',
          label: _agdCycle[_agdActionIndex].label,
          selected: _agdMode != _AgdFilterMode.none,
          onTap: _cycleAgd,
        ),
    ]);
    final count = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          '${_articles.length} текстов',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );

    Widget articleTile(int index) {
      final article = _articles[index];
      return ArticleTile(
          key: ValueKey(article.id),
          article: article,
          onTap: () => _openArticle(article));
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 44,
        automaticallyImplyLeading: false,
        actionsIconTheme: IconThemeData(color: scheme.primary),
        titleSpacing: glass ? 12 : null,
        title: glass
            ? GlassPanel(
                radius: 23,
                child: SizedBox(
                  width: double.infinity,
                  child: IconTheme(
                    data: IconThemeData(color: scheme.primary, size: 22),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: actions,
                    ),
                  ),
                ),
              )
            : null,
        actions: glass ? null : actions,
      ),
      body: CustomScrollView(
        key: PageStorageKey(
            '${glass ? 'glass' : 'classic'}-library-${_site.key}'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          if (ForeignAgentNotices.containsNotices(_site))
            SliverToBoxAdapter(
                child: LibraryNotice(
                    library: _site.key,
                    hasAuthors: ForeignAgentNotices.containsAuthors(_site))),
          if (glass) SliverToBoxAdapter(child: header),
          if (glass)
            SliverPersistentHeader(
              pinned: true,
              delegate: CollapsingLibraryPanel(
                search: search,
                categories: _site == AppSite.dugin4pt ? null : categories,
                categoryHeight:
                    (MediaQuery.textScalerOf(context).scale(14) * 1.4 + 24)
                        .clamp(52.0, double.infinity),
              ),
            )
          else
            SliverFloatingHeader(
              snapMode: FloatingHeaderSnapMode.scroll,
              child: ColoredBox(
                color: scheme.surface,
                child: Column(children: [
                  header,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: search,
                  ),
                  if (_site != AppSite.dugin4pt)
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          for (final source in _sourceChips)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _SourceChip(
                                label: source,
                                selected: _selectedSources.contains(source),
                                onTap: () => _toggleSource(source),
                              ),
                            ),
                          if (_site == AppSite.arcto)
                            _AgdChip(
                              label: _agdCycle[_agdActionIndex].label,
                              active: _agdMode != _AgdFilterMode.none,
                              onTap: _cycleAgd,
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                ]),
              ),
            ),
          if (!_loading) SliverToBoxAdapter(child: count),
          if (_loading || _articles.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                  child: _loading
                      ? const SiteLoader()
                      : const Text('Ничего не найдено')),
            )
          else
            SliverPadding(
              padding:
                  EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, index) => index.isOdd
                      ? const Divider(height: 1)
                      : articleTile(index ~/ 2),
                  childCount: _articles.length * 2 - 1,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Кликабельный чип-источник: иконка + подпись, рамка и заливка при выборе.
class _SourceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SourceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final iconPath = _sourceIcons[label];

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(usesGlass(context) ? 20 : 8),
      child: GlassPanel(
          blur: false,
          radius: usesGlass(context) ? 20 : 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: usesGlass(context)
                  ? (selected
                      ? scheme.primary.withValues(alpha: .22)
                      : Colors.transparent)
                  : (selected
                      ? scheme.primary
                      : scheme.surface.withValues(alpha: .85)),
              borderRadius: BorderRadius.circular(usesGlass(context) ? 20 : 8),
              border: usesGlass(context)
                  ? null
                  : Border.all(color: scheme.primary, width: 1.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (iconPath != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Image.asset(
                      iconPath,
                      width: 22,
                      height: 22,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: selected && !usesGlass(context)
                        ? scheme.onPrimary
                        : scheme.onSurface,
                  ),
                ),
              ],
            ),
          )),
    );
  }
}

/// Трёхпозиционный чип "АГД / ВСЕ / НЕ АГД".
class _AgdChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _AgdChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(usesGlass(context) ? 20 : 8),
      child: GlassPanel(
          blur: false,
          radius: usesGlass(context) ? 20 : 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: usesGlass(context)
                  ? (active
                      ? scheme.primary.withValues(alpha: .22)
                      : Colors.transparent)
                  : active
                      ? scheme.primary
                      : scheme.surface.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(usesGlass(context) ? 20 : 8),
              border: usesGlass(context)
                  ? null
                  : Border.all(color: scheme.primary, width: 1.2),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: active && !usesGlass(context)
                    ? scheme.onPrimary
                    : scheme.onSurface,
              ),
            ),
          )),
    );
  }
}
