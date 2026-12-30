import 'package:flutter/material.dart';

import '../models/article.dart';
import '../models/app_site.dart';
import '../models/foreign_agent_notice.dart';
import 'foreign_agent_notice.dart';

/// A clear reading hierarchy using the library's existing fonts and palette.
/// Only display whitespace is normalised; the stored article stays untouched.
class ArticleHeading extends StatelessWidget {
  final Article article;
  final Widget? cover;
  const ArticleHeading({super.key, required this.article, this.cover});

  String _display(String value) => value.replaceAll(RegExp(r'\s+'), ' ').trim();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final mentions = ForeignAgentNotices.mentions(article);
    final title = _display(article.title);
    final author = ForeignAgentNotices.isQuotation(article)
        ? ''
        : _display(article.author);
    final source =
        _display(article.source).replaceAll(RegExp(r',(?=[А-ЯЁ])'), ', ');
    final ft = article.site == AppSite.ft;
    final year = _display(article.year);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ForeignAgentNotices.authorOf(article) case final record?)
          Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: ForeignAgentNotice(author: record)),
        if (mentions.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ForeignAgentNotice(
                  author: mentions.first,
                  quotation: true,
                  extra: mentions.skip(1).toList())),
        if (cover != null) cover!,
        if (source.isNotEmpty) ...[
          Text(ft ? '> [ ${source.toUpperCase()} ]' : source,
              key: const ValueKey('article-heading-source'),
              style: theme.textTheme.labelLarge?.copyWith(
                  fontFamily: ft ? "IBM Plex Mono" : null,
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                  height: 1.4)),
          const SizedBox(height: 10),
        ],
        Semantics(
          header: true,
          child: SelectableText(title.isEmpty ? 'Без названия' : title,
              key: const ValueKey('article-heading-title'),
              style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: title.length > 110 ? 24 : 28,
                  fontWeight: FontWeight.w700,
                  height: 1.22,
                  color: colors.onSurface)),
        ),
        if (author.isNotEmpty || year.isNotEmpty) ...[
          const SizedBox(height: 16),
          if (author.isNotEmpty)
            SelectableText(author,
                key: const ValueKey('article-heading-author'),
                style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                    height: 1.4)),
          if (author.isNotEmpty && year.isNotEmpty) const SizedBox(height: 4),
          if (year.isNotEmpty)
            SelectableText(year,
                key: const ValueKey('article-heading-year'),
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: colors.onSurfaceVariant, height: 1.4)),
        ],
        const SizedBox(height: 20),
        Divider(height: 1, color: colors.outlineVariant),
        const SizedBox(height: 24),
      ],
    );
  }
}
