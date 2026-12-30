import '../models/foreign_agent_notice.dart';
import 'package:flutter/material.dart';

import '../models/article.dart';
import '../models/app_site.dart';
import 'ft_header.dart';
import '../db/database_helper.dart';
import 'favorite_swipe.dart';
import 'reading_progress_bar.dart';
import '../theme/interface_style.dart';

class ArticleTile extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;
  final bool inAuthorList;

  const ArticleTile(
      {super.key,
      required this.article,
      required this.onTap,
      this.inAuthorList = false});

  @override
  Widget build(BuildContext context) => FavoriteSwipe(
      articleId: article.id,
      favorite: article.favorite,
      onChanged: (value) =>
          DatabaseHelper.instance.setFavorite(article.id, value),
      builder: (favorite, busy) => _buildTile(context, favorite, busy));

  Widget _buildTile(BuildContext context, bool favorite, bool busy) {
    final ft = article.site == AppSite.ft;
    final subtitleParts = <String>[];
    if (!ft &&
        !inAuthorList &&
        article.author.isNotEmpty &&
        !ForeignAgentNotices.isQuotation(article)) {
      subtitleParts.add(article.author);
    }
    if (article.source.isNotEmpty) {
      subtitleParts.add(inAuthorList
          ? article.source.replaceAll(RegExp(r',(?=[А-ЯЁ])'), ', ')
          : article.source);
    }
    if (article.year.isNotEmpty) subtitleParts.add(article.year);

    final pixelRatio = MediaQuery.of(context).devicePixelRatio;
    final thumbnailCacheWidth =
        (48 * pixelRatio).round().clamp(64, 256).toInt();

    final tile = ListTile(
      leading: article.coverImage.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                article.coverImage,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                cacheWidth: thumbnailCacheWidth,
                filterQuality: FilterQuality.medium,
              ),
            )
          : null,
      title: Text(
        article.title,
        maxLines: ft ? 4 : 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitleTextStyle: inAuthorList || usesGlass(context)
          ? Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurface)
          : null,
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (subtitleParts.isNotEmpty)
            Text(subtitleParts.join(' · '),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          if (ForeignAgentNotices.label(article) case final label?)
            Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(label,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
          if (!inAuthorList || article.readingProgress > 0) ...[
            const SizedBox(height: 6),
            if (ft)
              FtProgress(value: article.readingProgress)
            else
              ReadingProgressBar(value: article.readingProgress),
          ],
        ],
      ),
      trailing: favorite ? const Icon(Icons.bookmark, size: 20) : null,
      onTap: busy ? null : onTap,
    );
    return usesGlass(context)
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Material(
              color: Theme.of(context).colorScheme.surface.withValues(
                  alpha: MediaQuery.highContrastOf(context) ? 1 : .9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: .08)),
              ),
              clipBehavior: Clip.antiAlias,
              child: tile,
            ))
        : tile;
  }
}
