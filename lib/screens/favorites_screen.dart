import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/app_site.dart';
import '../models/article.dart';
import '../models/article_sort.dart';
import '../widgets/article_tile.dart';
import '../widgets/sort_button.dart';
import '../widgets/theme_toggle_button.dart';
import 'article_screen.dart';
import '../widgets/site_loader.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  List<Article> _articles = [];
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
    // Refresh silently after reading.
    final articles = await DatabaseHelper.instance
        .getFavorites(SiteController.current.value);
    if (!mounted) return;
    setState(() {
      _articles = sortArticles(articles, SortController.order.value);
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
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 44,
        automaticallyImplyLeading: false,
        actionsIconTheme: IconThemeData(color: primary),
        actions: const [SortButton(), ThemeToggleButton()],
      ),
      body: _loading
          ? const Center(child: SiteLoader())
          : _articles.isEmpty
              ? const Center(child: Text('Пока ничего не добавлено'))
              : ListView.separated(
                  itemCount: _articles.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final article = _articles[index];
                    return ArticleTile(
                      key: ValueKey(article.id),
                      article: article,
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ArticleScreen(articleId: article.id),
                          ),
                        );
                        _load();
                      },
                    );
                  },
                ),
    );
  }
}
