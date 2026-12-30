import 'package:flutter/material.dart';
import '../models/article.dart';
import 'reading_progress_bar.dart';

class RecentArticleCard extends StatelessWidget {
  final Article article;
  final VoidCallback onOpen;
  const RecentArticleCard(
      {super.key, required this.article, required this.onOpen});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.history, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text('Последняя статья',
                                  style:
                                      Theme.of(context).textTheme.bodySmall)),
                          const Icon(Icons.arrow_forward, size: 20)
                        ]),
                        const SizedBox(height: 8),
                        Text(article.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600)),
                        if (article.author.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(article.author,
                              style: Theme.of(context).textTheme.bodySmall)
                        ],
                        const SizedBox(height: 12),
                        ReadingProgressBar(value: article.readingProgress),
                      ])),
            )),
      );
}
