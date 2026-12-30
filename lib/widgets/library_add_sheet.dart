import 'package:flutter/material.dart';
import '../theme/arcto_motion.dart';

enum LibraryAddAction { create, epub, fb2, zip }

/// Adapts Open UI / Speechify shot 0503 to local Arcto imports and theme.
Future<LibraryAddAction?> showLibraryAddSheet(BuildContext context) {
  return showModalBottomSheet<LibraryAddAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    sheetAnimationStyle: ArctoMotion.sheetStyle(context),
    builder: (_) => const LibraryAddSheet(),
  );
}

class LibraryAddSheet extends StatelessWidget {
  const LibraryAddSheet({super.key});
  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .60,
        minChildSize: .30,
        maxChildSize: .90,
        snap: true,
        snapAnimationDuration: MediaQuery.disableAnimationsOf(context)
            ? const Duration(milliseconds: 1)
            : ArctoMotion.settle,
        snapSizes: const [.60, .90],
        builder: (context, scroll) => ListView(
            controller: scroll,
            padding: EdgeInsets.fromLTRB(
                16, 0, 16, 16 + MediaQuery.paddingOf(context).bottom),
            children: [
              Row(children: [
                Expanded(
                    child: Text('Добавить материалы',
                        style: Theme.of(context).textTheme.titleLarge)),
                IconButton(
                    tooltip: 'Закрыть',
                    onPressed: () {
                      if (ModalRoute.of(context)?.isCurrent == true) {
                        Navigator.pop(context);
                      }
                    },
                    icon: const Icon(Icons.close)),
              ]),
              const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Text('Книги и библиотеки сохраняются на устройстве.')),
              for (final item in const [
                (
                  LibraryAddAction.create,
                  Icons.create_new_folder_outlined,
                  'Создать библиотеку',
                  'Пустая коллекция для своих книг'
                ),
                (
                  LibraryAddAction.epub,
                  Icons.menu_book_outlined,
                  'Импорт EPUB',
                  'Книга с разделением по главам'
                ),
                (
                  LibraryAddAction.fb2,
                  Icons.description_outlined,
                  'Импорт FB2',
                  'Книга с разделением по главам'
                ),
                (
                  LibraryAddAction.zip,
                  Icons.folder_zip_outlined,
                  'Загрузить библиотеку ZIP',
                  'Сохранённые тексты, избранное и прогресс'
                ),
              ])
                ListTile(
                  key: ValueKey('add-${item.$1.name}'),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  leading: Icon(item.$2,
                      color: Theme.of(context).colorScheme.primary),
                  title: Text(item.$3),
                  subtitle: Text(item.$4),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    if (ModalRoute.of(context)?.isCurrent == true) {
                      Navigator.pop(context, item.$1);
                    }
                  },
                ),
            ]),
      );
}
