import 'package:flutter/material.dart';

import 'reading_progress_bar.dart';

class AuthorListTile extends StatelessWidget {
  final String author;
  final double progress;
  final int? count;
  final VoidCallback onTap;
  const AuthorListTile(
      {super.key,
      required this.author,
      required this.progress,
      this.count,
      required this.onTap});

  String get _initials {
    final parts =
        author.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty);
    final letters = parts
        .take(2)
        .map((s) => s.replaceFirst(RegExp(r'^[^a-zA-Zа-яА-ЯёЁ0-9]+'), ''))
        .where((s) => s.isNotEmpty)
        .map((s) => s.characters.first.toUpperCase())
        .join();
    return letters.isEmpty ? '•' : letters;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = count ?? 0;
    final unit = (n % 100 >= 11 && n % 100 <= 14)
        ? 'статей'
        : switch (n % 10) {
            1 => 'статья',
            2 || 3 || 4 => 'статьи',
            _ => 'статей'
          };

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: ExcludeSemantics(
          child: CircleAvatar(
              radius: 21,
              backgroundColor: theme.colorScheme.primary.withValues(alpha: .12),
              foregroundColor: theme.colorScheme.primary,
              child: Text(_initials,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600)))),
      title: Text(author,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w600, height: 1.35)),
      subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (count != null)
              Text('$n $unit',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            if (progress > 0)
              ReadingProgressBar(
                  value: progress, label: 'Прочитано у автора $author')
          ])),
      trailing:
          Icon(Icons.chevron_right, size: 20, color: theme.colorScheme.primary),
      onTap: onTap,
    );
  }
}
