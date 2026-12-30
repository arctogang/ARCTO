import '../models/foreign_agent_notice.dart';
import '../widgets/foreign_agent_notice.dart';
import '../widgets/library_add_sheet.dart';
import '../widgets/glass_panel.dart';
import '../theme/interface_style.dart';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../widgets/favorite_swipe.dart';

import '../db/database_helper.dart';
import '../models/article.dart';
import '../models/user_library.dart';
import '../services/book_import_service.dart';
import 'article_screen.dart';

class UserLibrariesScreen extends StatefulWidget {
  const UserLibrariesScreen({super.key});
  @override
  State<UserLibrariesScreen> createState() => _UserLibrariesScreenState();
}

class _UserLibrariesScreenState extends State<UserLibrariesScreen> {
  List<UserLibrary> _libraries = [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final libraries = await DatabaseHelper.instance.getUserLibraries();
      if (mounted) {
        setState(() {
          _libraries = libraries;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Не удалось загрузить библиотеки: $e');
      }
    }
  }

  Future<void> _create() async {
    final details = await _libraryDetails(context);
    if (details == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await DatabaseHelper.instance.createUserLibrary(
        details[0],
        description: details[1],
      );
      await _load();
    } catch (e) {
      if (mounted) _message(context, 'Не удалось создать библиотеку: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showAddSheet() async {
    final action = await showLibraryAddSheet(context);
    if (!mounted || action == null) return;
    if (action == LibraryAddAction.create) {
      await _create();
      return;
    }
    await _import(extensions: [
      switch (action) {
        LibraryAddAction.epub => 'epub',
        LibraryAddAction.fb2 => 'fb2',
        LibraryAddAction.zip => 'zip',
        LibraryAddAction.create => throw StateError('Handled above'),
      }
    ]);
  }

  Future<void> _import(
      {List<String> extensions = const ['epub', 'fb2', 'zip']}) async {
    setState(() => _busy = true);
    try {
      final preview = await _pickBook(allowedExtensions: extensions);
      if (preview == null || !mounted) return;
      final accepted = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => _ImportPreviewScreen(preview: preview),
        ),
      );
      if (accepted != true || !mounted) return;
      final details = await _libraryDetails(
        context,
        name: preview.name,
        description: preview.description,
      );
      if (details == null || !mounted) return;
      final library = await DatabaseHelper.instance.createUserLibrary(
        details[0],
        description: details[1],
      );
      try {
        await DatabaseHelper.instance
            .importUserBooks(library.id, preview.books);
      } catch (_) {
        await DatabaseHelper.instance.deleteUserLibrary(library.id);
        rethrow;
      }
      await _load();
    } catch (e) {
      if (mounted) _message(context, 'Не удалось импортировать файл: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor:
            usesGlass(context) ? Theme.of(context).colorScheme.surface : null,
        appBar: AppBar(title: const Text('Мои библиотеки')),
        body: Column(
          children: [
            if (_busy) const LinearProgressIndicator(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _create,
                    icon: const Icon(Icons.add),
                    label: const Text('Создать'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _showAddSheet,
                    icon: const Icon(Icons.file_open),
                    label: const Text('Загрузить EPUB, FB2 или ZIP'),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(padding: const EdgeInsets.all(16), child: Text(_error!)),
            Expanded(
              child: _libraries.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Создайте библиотеку или загрузите книгу. Все тексты сохраняются на устройстве.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _libraries.length,
                      itemBuilder: (context, i) {
                        final library = _libraries[i];
                        return GlassPanel(
                            blur: false,
                            child: ListTile(
                              leading: const Icon(Icons.library_books),
                              title: Text(library.name),
                              subtitle: library.description.isEmpty
                                  ? null
                                  : Text(library.description),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: _busy
                                  ? null
                                  : () async {
                                      await Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => _UserLibraryScreen(
                                              library: library),
                                        ),
                                      );
                                      await _load();
                                    },
                            ));
                      },
                    ),
            ),
          ],
        ),
      );
}

class _UserLibraryScreen extends StatefulWidget {
  final UserLibrary library;
  const _UserLibraryScreen({required this.library});
  @override
  State<_UserLibraryScreen> createState() => _UserLibraryScreenState();
}

Map<int, String> _chapterLabels(List<Article> articles) => {
      for (final article in articles)
        if (ForeignAgentNotices.label(article) case final label?)
          article.id: label,
    };

class _UserLibraryScreenState extends State<_UserLibraryScreen> {
  Map<int, String> _labels = {};
  bool _hasAuthors = false;
  bool _indexed = false;
  List<Article> _articles = [];
  bool _busy = false;
  bool _favorites = false;
  String _query = '';
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    try {
      final articles = await DatabaseHelper.instance.getUserArticles(
        widget.library.id,
        query: _query,
        favoritesOnly: _favorites,
      );
      if (!mounted || request != _request) return;
      if (!_indexed) {
        final all = _query.isEmpty && !_favorites
            ? articles
            : await DatabaseHelper.instance.getUserArticles(widget.library.id);
        final labels = await compute(_chapterLabels, all);
        if (!mounted || request != _request) return;
        _labels = labels;
        _hasAuthors = all.any((a) => ForeignAgentNotices.authorOf(a) != null);
        _indexed = true;
      }
      if (mounted && request == _request) {
        setState(() {
          _articles = articles;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && request == _request) {
        setState(() => _error = 'Не удалось загрузить главы: $e');
      }
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) _message(context, 'Не удалось выполнить действие: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() => _run(() async {
        final preview = await _pickBook();
        if (preview == null || !mounted) return;
        final accepted = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
              builder: (_) => _ImportPreviewScreen(preview: preview)),
        );
        if (accepted != true || !mounted) return;
        final count = await DatabaseHelper.instance.importUserBooks(
          widget.library.id,
          preview.books,
        );
        if (count > 0) _indexed = false;
        await _load();
        if (mounted) {
          _message(
            context,
            count == 0
                ? 'Эти книги уже есть в библиотеке.'
                : 'Добавлено книг: $count',
          );
        }
      });

  Future<void> _export() => _run(() async {
        final preview = await DatabaseHelper.instance.exportUserLibrary(
          widget.library.id,
        );
        final bytes = await compute(BookImportService.exportZip, preview);
        final safeName = widget.library.name.replaceAll(
          RegExp(r'[<>:"/\\|?*]'),
          '_',
        );
        final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Экспорт библиотеки',
          fileName: '$safeName.zip',
          type: FileType.custom,
          allowedExtensions: ['zip'],
          bytes: bytes,
        );
        if (path != null && mounted) {
          _message(context, 'Библиотека экспортирована.');
        }
      });

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить библиотеку?'),
        content: const Text(
          'Будут удалены книги этой библиотеки, их избранное и прогресс чтения.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await DatabaseHelper.instance.deleteUserLibrary(widget.library.id);
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor:
            usesGlass(context) ? Theme.of(context).colorScheme.surface : null,
        appBar: AppBar(
          title: Text(widget.library.name),
          actions: [
            IconButton(
              tooltip: 'Добавить книгу',
              onPressed: _busy ? null : _import,
              icon: const Icon(Icons.file_open),
            ),
            IconButton(
              tooltip: 'Экспорт ZIP',
              onPressed: _busy ? null : _export,
              icon: const Icon(Icons.save_alt),
            ),
            IconButton(
              tooltip: 'Удалить библиотеку',
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        body: Column(
          children: [
            if (_busy) const LinearProgressIndicator(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: GlassPanel(
                  radius: 22,
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Поиск по названиям и тексту',
                      prefixIcon: const Icon(Icons.search),
                      filled: usesGlass(context) ? false : null,
                      enabledBorder:
                          usesGlass(context) ? InputBorder.none : null,
                      focusedBorder:
                          usesGlass(context) ? InputBorder.none : null,
                    ),
                    onChanged: (value) {
                      _query = value;
                      _load();
                    },
                  )),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: FilterChip(
                label: const Text('Только избранное'),
                selected: _favorites,
                onSelected: _busy
                    ? null
                    : (value) {
                        setState(() => _favorites = value);
                        _load();
                      },
              ),
            ),
            if (_error != null)
              Padding(padding: const EdgeInsets.all(16), child: Text(_error!)),
            Expanded(
              child: _articles.isEmpty
                  ? const Center(
                      child: Text(
                        'Главы не найдены. Добавьте книгу или измените поиск.',
                      ),
                    )
                  : ListView.builder(
                      itemCount: _articles.length + (_labels.isEmpty ? 0 : 1),
                      itemBuilder: (context, i) {
                        if (_labels.isNotEmpty && i == 0) {
                          return LibraryNotice(
                              library: 'user-${widget.library.id}',
                              hasAuthors: _hasAuthors);
                        }
                        final article = _articles[_labels.isEmpty ? i : i - 1];
                        return FavoriteSwipe(
                            key: ValueKey(article.id),
                            articleId: article.id,
                            favorite: article.favorite,
                            enabled: !_busy,
                            onChanged: (value) async {
                              await DatabaseHelper.instance
                                  .setFavorite(article.id, value);
                              await _load();
                            },
                            builder: (favorite, saving) => GlassPanel(
                                blur: false,
                                child: ListTile(
                                  title: Text(article.title),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        [
                                          article.source,
                                          article.author,
                                        ]
                                            .where((v) => v.isNotEmpty)
                                            .join(' · '),
                                      ),
                                      if (_labels[article.id] case final label?)
                                        Text(label,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600)),
                                      if (article.readingProgress > 0)
                                        Text(
                                          'Прочитано ${(article.readingProgress * 100).round()}%',
                                        ),
                                    ],
                                  ),
                                  trailing: IconButton(
                                    tooltip: favorite
                                        ? 'Убрать из избранного'
                                        : 'В избранное',
                                    icon: Icon(
                                      favorite ? Icons.star : Icons.star_border,
                                    ),
                                    onPressed: saving
                                        ? null
                                        : () => _run(() async {
                                              await DatabaseHelper.instance
                                                  .setFavorite(
                                                article.id,
                                                !favorite,
                                              );
                                              await _load();
                                            }),
                                  ),
                                  onTap: saving
                                      ? null
                                      : () async {
                                          await Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) => ArticleScreen(
                                                  articleId: article.id),
                                            ),
                                          );
                                          await _load();
                                        },
                                )));
                      },
                    ),
            ),
          ],
        ),
      );
}

class _ImportPreviewScreen extends StatelessWidget {
  final LibraryImportPreview preview;
  const _ImportPreviewScreen({required this.preview});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor:
            usesGlass(context) ? Theme.of(context).colorScheme.surface : null,
        appBar: AppBar(title: const Text('Предпросмотр импорта')),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(preview.name,
                      style: Theme.of(context).textTheme.titleLarge),
                  const Text(
                    'Проверьте главы. Нажмите на главу, чтобы прочитать её до сохранения.',
                  ),
                  for (final warning in preview.warnings)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(warning),
                    ),
                  for (final book in preview.books)
                    ExpansionTile(
                      title: Text(book.title),
                      subtitle: Text(
                        '${book.author.isEmpty ? '' : '${book.author} · '}${book.chapters.length} глав',
                      ),
                      children: [
                        for (final chapter in book.chapters)
                          GlassPanel(
                              blur: false,
                              child: ListTile(
                                title: Text(chapter.title),
                                trailing: const Icon(Icons.visibility_outlined),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => Scaffold(
                                      appBar:
                                          AppBar(title: Text(chapter.title)),
                                      body: SingleChildScrollView(
                                        padding: const EdgeInsets.all(16),
                                        child: SelectableText(chapter.text),
                                      ),
                                    ),
                                  ),
                                ),
                              )),
                      ],
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: preview.books.isEmpty
                      ? null
                      : () => Navigator.pop(context, true),
                  icon: const Icon(Icons.check),
                  label: const Text('Сохранить в библиотеку'),
                ),
              ),
            ),
          ],
        ),
      );
}

Future<LibraryImportPreview?> _pickBook(
    {List<String> allowedExtensions = const ['epub', 'fb2', 'zip']}) async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: allowedExtensions,
    withData: true,
    allowMultiple: false,
  );
  if (result == null) return null;
  final file = result.files.single;
  final bytes = file.bytes;
  if (bytes == null) throw const FormatException('Не удалось прочитать файл.');
  return compute(_parseBook, (file.name, bytes));
}

LibraryImportPreview _parseBook((String, Uint8List) input) =>
    BookImportService.parse(input.$1, input.$2);

Future<List<String>?> _libraryDetails(
  BuildContext context, {
  String name = '',
  String description = '',
}) =>
    showDialog<List<String>>(
      context: context,
      builder: (_) =>
          _LibraryDetailsDialog(name: name, description: description),
    );

class _LibraryDetailsDialog extends StatefulWidget {
  final String name;
  final String description;
  const _LibraryDetailsDialog({required this.name, required this.description});
  @override
  State<_LibraryDetailsDialog> createState() => _LibraryDetailsDialogState();
}

class _LibraryDetailsDialogState extends State<_LibraryDetailsDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _description = TextEditingController(text: widget.description);
  final _form = GlobalKey<FormState>();
  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Название библиотеки'),
        content: Form(
            key: _form,
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                  controller: _name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Название'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Введите название'
                      : null),
              TextFormField(
                  controller: _description,
                  decoration: const InputDecoration(
                      labelText: 'Описание (необязательно)'),
                  maxLines: 3),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () {
                if (_form.currentState!.validate()) {
                  Navigator.pop(
                      context, [_name.text.trim(), _description.text.trim()]);
                }
              },
              child: const Text('Создать')),
        ],
      );
}

void _message(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
