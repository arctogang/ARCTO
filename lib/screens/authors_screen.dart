import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/app_site.dart';
import '../models/article.dart';
import '../models/author_names.dart';
import '../models/article_sort.dart';
import '../widgets/article_tile.dart';
import '../widgets/author_list_tile.dart';
import '../widgets/reading_progress_bar.dart';
import '../widgets/sort_button.dart';
import '../widgets/theme_toggle_button.dart';
import 'article_screen.dart';
import '../widgets/site_loader.dart';
import '../widgets/site_background.dart';
import '../theme/archive_theme.dart';

// A single moving surface, with no zoom or snapshot of the previous route.
Route<void> _authorRoute(BuildContext context, Widget page) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  return PageRouteBuilder<void>(
    transitionDuration: Duration(milliseconds: reduced ? 0 : 185),
    reverseTransitionDuration: Duration(milliseconds: reduced ? 0 : 155),
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, animation, __, child) => SlideTransition(
      position: animation
          .drive(CurveTween(curve: Curves.easeOutCubic))
          .drive(Tween(begin: const Offset(1, 0), end: Offset.zero)),
      child: RepaintBoundary(child: child),
    ),
  );
}

class AuthorsScreen extends StatefulWidget {
  const AuthorsScreen({super.key});

  @override
  State<AuthorsScreen> createState() => _AuthorsScreenState();
}

class _AuthorsScreenState extends State<AuthorsScreen> {
  List<String> _authors = [];
  Map<String, AuthorStats> _stats = {};
  int _request = 0;
  bool _loading = true;
  final _search = TextEditingController();

  String _searchKey(String value) =>
      value.toLowerCase().replaceAll('ё', 'е').trim();

  String _sortKey(String value) =>
      _searchKey(value).replaceFirst(RegExp(r'^[^a-zа-я0-9]+'), '');

  int _alphabet(String value) => RegExp(r'^[а-я]').hasMatch(value)
      ? 0
      : RegExp(r'^[a-z]').hasMatch(value)
          ? 1
          : 2;

  List<String> get _visibleAuthors {
    final query = AuthorNames.key(_search.text);
    return query.isEmpty
        ? _authors
        : _authors
            .where((name) =>
                AuthorNames.key(name).contains(query) ||
                _stats[name]!
                    .bylines
                    .any((raw) => AuthorNames.key(raw).contains(query)))
            .toList();
  }

  @override
  void initState() {
    super.initState();
    DatabaseHelper.instance.changes.addListener(_refreshProgress);
    _load();
  }

  void _refreshProgress() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    final site = SiteController.current.value;
    final request = ++_request;
    final stats = await DatabaseHelper.instance.getAuthorStats(site);
    if (!mounted ||
        request != _request ||
        site != SiteController.current.value) {
      return;
    }
    final names = stats.keys.toList(growable: false);
    final keys = {for (final name in names) name: _sortKey(name)};
    final publication =
        RegExp(r'^["«]|отдельный выпуск|№\s*\d', caseSensitive: false);
    final groups = {
      for (final name in names)
        name: publication.hasMatch(name.trim()) ? 3 : _alphabet(keys[name]!)
    };
    names.sort((a, b) {
      final group = groups[a]!.compareTo(groups[b]!);
      if (group != 0) return group;
      final order = keys[a]!.compareTo(keys[b]!);
      return order == 0 ? a.compareTo(b) : order;
    });
    setState(() {
      _authors = names;
      _stats = stats;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _search.dispose();
    DatabaseHelper.instance.changes.removeListener(_refreshProgress);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final authors = _visibleAuthors;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 44,
        automaticallyImplyLeading: false,
        foregroundColor: primary,
        title: const Text('Авторы'),
        actionsIconTheme: IconThemeData(color: primary),
        actions: const [ThemeToggleButton()],
      ),
      body: _loading
          ? const Center(child: SiteLoader())
          : CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                  SliverToBoxAdapter(
                      child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: TextField(
                            controller: _search,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                                hintText: 'Найти автора',
                                prefixIcon: const Icon(Icons.search),
                                suffixIcon: _search.text.isEmpty
                                    ? null
                                    : IconButton(
                                        tooltip: 'Очистить поиск авторов',
                                        onPressed: () =>
                                            setState(_search.clear),
                                        icon: const Icon(Icons.close))),
                            onChanged: (_) => setState(() {}),
                          ))),
                  SliverToBoxAdapter(
                      child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                          child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                  _search.text.trim().isEmpty
                                      ? 'Авторы: ${authors.length}'
                                      : 'Найдено: ${authors.length}',
                                  style:
                                      Theme.of(context).textTheme.bodySmall)))),
                  if (authors.isEmpty)
                    SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                            child: Text(_authors.isEmpty
                                ? 'В этой библиотеке пока нет авторов'
                                : 'Авторы не найдены')))
                  else
                    SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
                      if (index.isOdd) {
                        return Divider(
                            height: 1,
                            indent: 74,
                            endIndent: 16,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: .14));
                      }
                      final author = authors[index ~/ 2];
                      return AuthorListTile(
                        key: ValueKey(author),
                        author: author,
                        progress: _stats[author]!.progress,
                        count: _stats[author]!.count,
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          Navigator.of(context).push(_authorRoute(
                              context, AuthorArticlesScreen(author: author)));
                        },
                      );
                    }, childCount: authors.length * 2 - 1)),
                ]),
    );
  }
}

class AuthorArticlesScreen extends StatefulWidget {
  final String author;

  const AuthorArticlesScreen({super.key, required this.author});

  @override
  State<AuthorArticlesScreen> createState() => _AuthorArticlesScreenState();
}

class _AuthorArticlesScreenState extends State<AuthorArticlesScreen> {
  List<Article> _articles = [];
  int _request = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    DatabaseHelper.instance.changes.addListener(_refreshProgress);
    SortController.order.addListener(_refreshProgress);
    _load();
  }

  void _refreshProgress() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final articles = await DatabaseHelper.instance
        .getByAuthor(SiteController.current.value, widget.author);
    if (!mounted || request != _request) return;
    setState(() {
      _articles = sortAuthorArticles(articles, SortController.order.value);
      _loading = false;
    });
  }

  @override
  void dispose() {
    DatabaseHelper.instance.changes.removeListener(_refreshProgress);
    SortController.order.removeListener(_refreshProgress);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final content = _loading
        ? const Center(child: SiteLoader())
        : Column(children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Статьи: ${_articles.length}',
                        style: Theme.of(context).textTheme.bodySmall))),
            Expanded(
                child: _articles.isEmpty
                    ? const Center(child: Text('Статьи автора не найдены'))
                    : ListView.separated(
                        itemCount: _articles.length,
                        separatorBuilder: (_, __) => Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: scheme.onSurface.withValues(alpha: .16)),
                        itemBuilder: (context, index) {
                          final article = _articles[index];
                          return ArticleTile(
                            key: ValueKey(article.id),
                            article: article,
                            inAuthorList: true,
                            onTap: () => Navigator.of(context).push(
                                _authorRoute(context,
                                    ArticleScreen(articleId: article.id))),
                          );
                        },
                      )),
          ]);
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: Text(AuthorNames.display(widget.author),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: Theme.of(context).textTheme.titleMedium?.fontSize)),
        actions: const [SortButton()],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(32),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: ReadingProgressBar(
              foregroundColor: Theme.of(context).appBarTheme.foregroundColor,
              label: 'Прочитано у автора',
              value: _articles.isEmpty
                  ? 0
                  : _articles.fold<double>(
                          0, (sum, a) => sum + a.readingProgress) /
                      _articles.length,
            ),
          ),
        ),
      ),
      body: usesArchive(context)
          ? content
          : SiteBackground(child: SizedBox.expand(child: content)),
    );
  }
}
