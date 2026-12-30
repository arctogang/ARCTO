import 'package:flutter/material.dart';
import '../../models/article.dart';
import '../sort_button.dart';
import 'archive_components.dart';
import 'archive_catalog.dart';

class ArchiveAuthorPage extends StatelessWidget {
  final String author;
  final List<Article> articles;
  final bool loading;
  final ValueChanged<Article> onOpen;
  const ArchiveAuthorPage(
      {super.key,
      required this.author,
      required this.articles,
      required this.loading,
      required this.onOpen});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Автор'), actions: const [SortButton()]),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: LayoutBuilder(builder: (context, box) {
                      final image = ArchiveImage(
                          asset: archivePortrait(author),
                          name: author,
                          height: 220,
                          openOriginal: true);
                      final info = Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const ArchiveMeta(
                                    'Автор / локальная коллекция'),
                                const SizedBox(height: 12),
                                Text(author,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium),
                                const SizedBox(height: 16),
                                if (!loading)
                                  Text(
                                      '${articles.length} материалов в этой библиотеке',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                              ]));
                      return box.maxWidth >= 600
                          ? Row(children: [
                              SizedBox(width: 240, child: image),
                              Expanded(child: info)
                            ])
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [image, info]);
                    })))),
        const SliverToBoxAdapter(
            child: Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: ArchiveMeta('Тексты автора'))),
        if (loading)
          const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()))
        else if (articles.isEmpty)
          const SliverFillRemaining(
              child: Center(child: Text('Материалов пока нет')))
        else
          SliverList.separated(
              itemCount: articles.length,
              itemBuilder: (_, i) => ArchiveArticleRow(
                  article: articles[i], onTap: () => onOpen(articles[i])),
              separatorBuilder: (_, __) => const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Divider())),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ]));
}
