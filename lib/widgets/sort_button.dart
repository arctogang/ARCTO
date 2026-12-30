import '../theme/interface_style.dart';
import 'glass_panel.dart';
import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/article_sort.dart';
import '../models/startup_shuffle.dart';

/// Кнопка «Сортировка» рядом со сменой темы: выбор порядка списка статей.
class SortButton extends StatelessWidget {
  final bool libraryFeed;
  const SortButton({super.key, this.libraryFeed = false});

  Future<void> _choose(BuildContext context) async {
    final current = SortController.order.value;
    final shuffled = libraryFeed && StartupShuffle.active.value;
    final picked = await showModalBottomSheet<ArticleSort>(
      context: context,
      showDragHandle: !usesGlass(context),
      backgroundColor: usesGlass(context) ? Colors.transparent : null,
      builder: (context) => GlassPanel(
          child: SafeArea(
        child: SingleChildScrollView(
            child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Сортировка',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            if (libraryFeed && StartupShuffle.preference.value)
              ListTile(
                leading: const Icon(Icons.shuffle),
                title: const Text('Случайный порядок при запуске'),
                selected: shuffled,
                trailing: shuffled ? const Icon(Icons.check) : null,
                onTap: () {
                  StartupShuffle.active.value = true;
                  Navigator.of(context).pop();
                },
              ),
            for (final sort in ArticleSort.values)
              ListTile(
                leading: Icon(sort.icon),
                title: Text(sort.label),
                subtitle: switch (sort) {
                  ArticleSort.dateNewest ||
                  ArticleSort.dateOldest =>
                    const Text('Тексты без даты — в начале'),
                  ArticleSort.readFirst =>
                    const Text('Недочитанные и непрочитанные — ниже'),
                  _ => null,
                },
                trailing: !shuffled && sort == current
                    ? const Icon(Icons.check)
                    : null,
                selected: !shuffled && sort == current,
                onTap: () => Navigator.of(context).pop(sort),
              ),
            const SizedBox(height: 8),
          ],
        )),
      )),
    );
    if (picked == null) return;
    StartupShuffle.active.value = false;
    if (picked == current) return;
    SortController.order.value = picked;
    await DatabaseHelper.instance.setMeta('article_sort', picked.name);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation:
          Listenable.merge([SortController.order, StartupShuffle.active]),
      builder: (context, _) => IconButton(
        tooltip: libraryFeed && StartupShuffle.active.value
            ? 'Сортировка: случайный порядок при запуске'
            : 'Сортировка: ${SortController.order.value.label.toLowerCase()}',
        icon: Icon(libraryFeed && StartupShuffle.active.value
            ? Icons.shuffle
            : SortController.order.value.icon),
        onPressed: () => _choose(context),
      ),
    );
  }
}
