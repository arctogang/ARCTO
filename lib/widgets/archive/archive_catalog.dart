import '../../models/app_site.dart';
import 'package:flutter/material.dart';
import '../../models/article.dart';
import '../../models/foreign_agent_notice.dart';
import '../foreign_agent_notice.dart';
import 'archive_components.dart';

class ArchiveArticleRow extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;
  const ArchiveArticleRow(
      {super.key, required this.article, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
      color: Colors.transparent,
      child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                        width: 52,
                        height: 64,
                        child: ArchiveImage(
                            asset: article.coverImage.isNotEmpty
                                ? article.coverImage
                                : archivePortrait(article.author),
                            name: article.author))),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      if (article.author.isNotEmpty &&
                          !ForeignAgentNotices.isQuotation(article))
                        Text(article.author,
                            style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(article.title,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600)),
                      if (article.year.isNotEmpty ||
                          article.source.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                            [article.year, article.source]
                                .where((s) => s.isNotEmpty)
                                .join(' · '),
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                      if (ForeignAgentNotices.label(article)
                          case final label?) ...[
                        const SizedBox(height: 8),
                        Text(label,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface)),
                      ],
                      if (article.readingProgress > 0) ...[
                        const SizedBox(height: 10),
                        ArchiveDots(progress: article.readingProgress)
                      ],
                    ])),
                if (article.favorite)
                  const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(Icons.bookmark, size: 20)),
              ]))));
}

class ArchiveCatalogView extends StatelessWidget {
  final List<Article> articles;
  final bool loading;
  final String title;
  final Widget header;
  final Widget? recent;
  final TextEditingController searchController;
  final ValueChanged<String> onQuery;
  final List<String> categories;
  final Set<String> selected;
  final ValueChanged<String> onCategory;
  final VoidCallback onReset;
  final ValueChanged<Article> onOpen;
  final List<Widget> actions;
  const ArchiveCatalogView(
      {super.key,
      required this.articles,
      required this.loading,
      required this.title,
      required this.header,
      this.recent,
      required this.searchController,
      required this.onQuery,
      required this.categories,
      required this.selected,
      required this.onCategory,
      required this.onReset,
      required this.onOpen,
      required this.actions});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
          title: const Text('Библиотека'),
          automaticallyImplyLeading: false,
          actions: actions),
      body: CustomScrollView(
          key: PageStorageKey('archive-catalog-$title'),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            if (ForeignAgentNotices.containsNotices(
                SiteController.current.value))
              SliverToBoxAdapter(
                  child: LibraryNotice(
                      library: SiteController.current.value.key,
                      hasAuthors: ForeignAgentNotices.containsAuthors(
                          SiteController.current.value))),
            SliverFloatingHeader(
                snapMode: FloatingHeaderSnapMode.scroll,
                child: ColoredBox(color: scheme.surface, child: header)),
            if (recent != null) SliverToBoxAdapter(child: recent!),
            SliverFloatingHeader(
                snapMode: FloatingHeaderSnapMode.scroll,
                child: ColoredBox(
                    color: scheme.surface,
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                        child: Column(children: [
                          TextField(
                              controller: searchController,
                              onChanged: onQuery,
                              decoration: InputDecoration(
                                  hintText: 'Автор, название или фраза',
                                  prefixIcon: const Icon(Icons.search),
                                  suffixIcon:
                                      ValueListenableBuilder<TextEditingValue>(
                                          valueListenable: searchController,
                                          builder: (_, v, __) => v.text.isEmpty
                                              ? const SizedBox.shrink()
                                              : IconButton(
                                                  tooltip: 'Очистить поиск',
                                                  icon: const Icon(Icons.close),
                                                  onPressed: () {
                                                    searchController.clear();
                                                    onQuery('');
                                                  })))),
                          if (categories.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(children: [
                                  Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                          label: const Text('Все тексты'),
                                          selected: selected.isEmpty,
                                          onSelected: (_) => onReset())),
                                  for (final category in categories)
                                    Padding(
                                        padding:
                                            const EdgeInsets.only(right: 8),
                                        child: ChoiceChip(
                                            label: Text(category),
                                            selected:
                                                selected.contains(category),
                                            onSelected: (_) =>
                                                onCategory(category))),
                                ])),
                          ],
                        ])))),
            SliverToBoxAdapter(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                    child: ArchiveMeta(loading
                        ? 'Загрузка текстов'
                        : '${articles.length} материалов / офлайн'))),
            if (loading)
              const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()))
            else if (articles.isEmpty)
              SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                      child: Padding(
                          padding: const EdgeInsets.all(20),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.search_off, size: 40),
                            const SizedBox(height: 16),
                            Text('Ничего не найдено',
                                style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: 16),
                            OutlinedButton(
                                onPressed: onReset,
                                child: const Text('Сбросить фильтры')),
                          ]))))
            else
              SliverList.separated(
                  itemCount: articles.length,
                  itemBuilder: (_, i) => ArchiveArticleRow(
                      article: articles[i], onTap: () => onOpen(articles[i])),
                  separatorBuilder: (_, __) => const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Divider())),
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ]),
    );
  }
}
