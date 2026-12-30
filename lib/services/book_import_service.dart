import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:xml/xml.dart';

import '../models/user_library.dart';

/// Portable, text-only imports. All archive access stays in memory.
class BookImportService {
  static const maxInputBytes = 32 * 1024 * 1024;
  static const maxExpandedBytes = 64 * 1024 * 1024;
  static const maxEntryBytes = 16 * 1024 * 1024;

  static LibraryImportPreview parse(String filename, Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxInputBytes) {
      throw const FormatException('Пустой файл или файл больше 32 МБ.');
    }
    final ext = filename.toLowerCase().split('.').last;
    try {
      if (ext == 'fb2') return _fb2(bytes);
      if (ext == 'epub') return _epub(_archive(bytes));
      if (ext == 'zip') return _portable(_archive(bytes));
      throw const FormatException('Поддерживаются EPUB, FB2 и ZIP библиотеки.');
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
          'Не удалось прочитать книгу: повреждённый или неподдерживаемый файл.');
    }
  }

  static Map<String, ArchiveFile> _archive(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes, verify: true);
    if (archive.length > 5000) {
      throw const FormatException('Слишком много файлов в архиве.');
    }
    var total = 0;
    final files = <String, ArchiveFile>{};
    for (final file in archive) {
      final name = file.name.replaceAll('\\', '/');
      if (name.startsWith('/') ||
          name.contains(':') ||
          name.split('/').contains('..')) {
        throw const FormatException('Небезопасный путь в архиве.');
      }
      if (!file.isFile) continue;
      total += file.size;
      if (file.size > maxEntryBytes || total > maxExpandedBytes) {
        throw const FormatException('Распакованный архив слишком велик.');
      }
      if (files.containsKey(name)) {
        throw const FormatException('Повторяющиеся имена файлов в архиве.');
      }
      files[name] = file;
    }
    return files;
  }

  static Uint8List _read(Map<String, ArchiveFile> files, String path) {
    final file = files[path];
    if (file == null) throw FormatException('Не найден файл $path.');
    final output = _BoundedOutput(file.size);
    final raw = file.rawContent;
    if (raw is! ZipFile || (raw.flags & 1) != 0) {
      throw const FormatException('Зашифрованные архивы не поддерживаются.');
    }
    if (raw.compressionMethod == CompressionType.deflate) {
      // The pure Dart streaming decoder checks the output limit while inflating,
      // including when a malicious ZIP lies about its uncompressed size.
      const ZLibDecoderWeb()
          .decodeStream(raw.getStream(decompress: false), output, raw: true);
    } else if (raw.compressionMethod == CompressionType.none) {
      output.writeStream(raw.getStream(decompress: false));
    } else {
      throw const FormatException('Неподдерживаемое сжатие ZIP.');
    }
    final bytes = output.getBytes();
    if (bytes.length > maxEntryBytes || bytes.length != file.size) {
      throw const FormatException('Некорректный размер файла в архиве.');
    }
    if (file.crc32 != null && getCrc32(bytes) != file.crc32) {
      throw const FormatException('Контрольная сумма файла не совпадает.');
    }
    return Uint8List.fromList(bytes);
  }

  static XmlDocument _xml(Uint8List bytes) {
    final text = _decode(bytes);
    if (RegExp(r'<!ENTITY', caseSensitive: false).hasMatch(text)) {
      throw const FormatException(
          'XML с пользовательскими сущностями не поддерживается.');
    }
    const entities = {
      'nbsp': 160,
      'mdash': 8212,
      'ndash': 8211,
      'hellip': 8230,
      'laquo': 171,
      'raquo': 187,
      'ldquo': 8220,
      'rdquo': 8221,
      'lsquo': 8216,
      'rsquo': 8217,
      'copy': 169,
      'reg': 174,
      'bull': 8226
    };
    return XmlDocument.parse(text.replaceAllMapped(RegExp(r'&([a-zA-Z]+);'),
        (m) => entities.containsKey(m[1]) ? '&#${entities[m[1]]};' : m[0]!));
  }

  static String _decode(Uint8List bytes) {
    final prefix = latin1.decode(bytes.take(160).toList());
    if (RegExp(r'windows-1251|cp1251', caseSensitive: false).hasMatch(prefix)) {
      const lower =
          'ЂЃ‚ѓ„…†‡€‰Љ‹ЊЌЋЏђ‘’“”•–—\uFFFD™љ›њќћџ ЎўЈ¤Ґ¦§Ё©Є«¬­®Ї°±Ііґµ¶·ё№є»јЅѕї';
      return String.fromCharCodes(bytes.map((b) => b < 128
          ? b
          : b >= 192
              ? b + 848
              : lower.codeUnitAt(b - 128)));
    }
    if (bytes.length >= 2 &&
        (bytes[0] == 255 && bytes[1] == 254 ||
            bytes[0] == 254 && bytes[1] == 255)) {
      final little = bytes[0] == 255;
      return String.fromCharCodes([
        for (var i = 2; i + 1 < bytes.length; i += 2)
          little ? bytes[i] | bytes[i + 1] << 8 : bytes[i] << 8 | bytes[i + 1]
      ]);
    }
    return utf8.decode(bytes).replaceFirst('\uFEFF', '');
  }

  static Iterable<XmlElement> _all(XmlNode node, String name) =>
      node.descendants
          .whereType<XmlElement>()
          .where((e) => e.name.local == name);
  static String _plain(String text) => text
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll('[img:', '[image:');
  static String _first(XmlNode node, String name, [String fallback = '']) {
    final found = _all(node, name);
    return found.isEmpty ? fallback : _plain(found.first.innerText);
  }

  static String _inline(XmlNode node) {
    if (node is XmlText) return node.value;
    if (node is! XmlElement) return '';
    if (node.name.local == 'br') return '\uE000';
    if ({'script', 'style', 'img', 'image'}.contains(node.name.local)) {
      return '';
    }
    return node.children.map(_inline).join();
  }

  static String _lines(XmlNode node) =>
      _inline(node).split('\uE000').map(_plain).join('\n').trim();

  static ImportedBook _book(
      String title, String author, List<ImportedChapter> chapters) {
    if (chapters.isEmpty || chapters.length > 10000) {
      throw const FormatException(
          'Книга не содержит текста или содержит слишком много глав.');
    }
    final normalized = jsonEncode({
      'title': title,
      'author': author,
      'chapters':
          chapters.map((c) => {'title': c.title, 'text': c.text}).toList()
    });
    return ImportedBook(
        fingerprint: sha256.convert(utf8.encode(normalized)).toString(),
        title: title,
        author: author,
        chapters: chapters);
  }

  static LibraryImportPreview _fb2(Uint8List bytes) {
    final doc = _xml(bytes);
    if (doc.rootElement.name.local != 'FictionBook') {
      throw const FormatException('Это не книга FB2.');
    }
    final title = _first(doc, 'book-title', 'Без названия');
    final info = _all(doc, 'title-info').firstOrNull;
    final author = info == null
        ? ''
        : _all(info, 'author')
            .map((a) => a.childElements
                .map((e) => _plain(e.innerText))
                .where((s) => s.isNotEmpty)
                .join(' '))
            .join(', ');
    final chapters = <ImportedChapter>[];
    late void Function(XmlElement, String) section;
    section = (XmlElement sectionElement, String fallback) {
      final ownTitle = sectionElement.childElements
          .where((e) => e.name.local == 'title')
          .firstOrNull;
      final heading = ownTitle == null ? fallback : _plain(ownTitle.innerText);
      final buffer = <String>[];
      final startCount = chapters.length;
      void flush() {
        if (buffer.isNotEmpty) {
          chapters
              .add(ImportedChapter(title: heading, text: buffer.join('\n\n')));
          buffer.clear();
        }
      }

      for (final child in sectionElement.children) {
        if (child is XmlElement) {
          if (child.name.local == 'title') continue;
          if (child.name.local == 'section') {
            flush();
            section(child, heading);
          } else if (child.name.local != 'image') {
            final text = _fbText(child);
            if (text.isNotEmpty) buffer.add(text);
          }
        } else if (child is XmlText && child.value.trim().isNotEmpty) {
          buffer.add(_plain(child.value));
        }
      }
      flush();
      if (chapters.length == startCount &&
          ownTitle != null &&
          heading.isNotEmpty) {
        chapters.add(ImportedChapter(title: heading, text: heading));
      }
    };
    for (final body in _all(doc, 'body')) {
      section(
          body, body.getAttribute('name') == 'notes' ? 'Примечания' : title);
    }
    return LibraryImportPreview(
        name: title,
        books: [_book(title, author, chapters)],
        warnings: _all(doc, 'image').isEmpty
            ? []
            : ['Иллюстрации не включены в текстовый импорт.']);
  }

  static String _fbText(XmlElement node) {
    if (node.childElements.isEmpty) return _lines(node);
    const blocks = {'p', 'v', 'subtitle', 'text-author', 'empty-line'};
    if (blocks.contains(node.name.local)) return _lines(node);
    return node.children
        .map((n) => n is XmlElement
            ? _fbText(n)
            : n is XmlText
                ? _plain(n.value)
                : '')
        .where((s) => s.isNotEmpty)
        .join('\n');
  }

  static LibraryImportPreview _epub(Map<String, ArchiveFile> files) {
    final container = _xml(_read(files, 'META-INF/container.xml'));
    final opfPath =
        _all(container, 'rootfile').first.getAttribute('full-path')!;
    final opf = _xml(_read(files, opfPath));
    final base = opfPath.contains('/')
        ? opfPath.substring(0, opfPath.lastIndexOf('/') + 1)
        : '';
    final title = _first(opf, 'title', 'Без названия');
    final author =
        _all(opf, 'creator').map((e) => _plain(e.innerText)).join(', ');
    final manifest = {
      for (final e in _all(opf, 'item')) e.getAttribute('id'): e
    };
    final chapters = <ImportedChapter>[];
    var images = false;
    for (final ref in _all(opf, 'itemref')) {
      final item = manifest[ref.getAttribute('idref')];
      if (item == null) {
        throw const FormatException('Некорректное оглавление EPUB.');
      }
      final href = item.getAttribute('href')!;
      final path = _resolve(base, Uri.decodeComponent(href.split('#').first));
      final doc = _xml(_read(files, path));
      images = images ||
          _all(doc, 'img').isNotEmpty ||
          _all(doc, 'image').isNotEmpty;
      final body = _all(doc, 'body').firstOrNull ?? doc.rootElement;
      var heading = _first(doc, 'title', 'Глава ${chapters.length + 1}');
      var pendingHeading = false;
      final buffer = <String>[];
      void flush() {
        if (buffer.isNotEmpty || pendingHeading) {
          chapters.add(ImportedChapter(
              title: heading,
              text: buffer.isEmpty ? heading : buffer.join('\n\n')));
          buffer.clear();
          pendingHeading = false;
        }
      }

      void visit(XmlNode node) {
        if (node is XmlText) {
          final t = _plain(node.value);
          if (t.isNotEmpty) buffer.add(t);
          return;
        }
        if (node is! XmlElement) return;
        final tag = node.name.local.toLowerCase();
        if ({'script', 'style', 'img', 'image'}.contains(tag)) return;
        if ({'h1', 'h2'}.contains(tag)) {
          flush();
          heading = _plain(node.innerText);
          pendingHeading = heading.isNotEmpty;
          return;
        }
        if ({'p', 'li', 'h3', 'h4', 'h5', 'h6', 'pre', 'dt', 'dd', 'tr'}
            .contains(tag)) {
          final t = _lines(node);
          if (t.isNotEmpty) buffer.add(t);
          return;
        }
        for (final child in node.children) {
          visit(child);
        }
      }

      visit(body);
      flush();
    }
    return LibraryImportPreview(
        name: title,
        books: [_book(title, author, chapters)],
        warnings:
            images ? ['Иллюстрации не включены в текстовый импорт.'] : []);
  }

  static String _resolve(String base, String href) {
    if (href.contains(':') || href.startsWith('/') || href.contains('\\')) {
      throw const FormatException('Некорректный путь EPUB.');
    }
    final parts = <String>[];
    for (final part in '$base$href'.split('/')) {
      if (part == '..') {
        if (parts.isEmpty) {
          throw const FormatException('Некорректный путь EPUB.');
        }
        parts.removeLast();
      } else if (part.isNotEmpty && part != '.') {
        parts.add(part);
      }
    }
    return parts.join('/');
  }

  static LibraryImportPreview _portable(Map<String, ArchiveFile> files) {
    final data = jsonDecode(utf8.decode(_read(files, 'manifest.json')));
    if (data is! Map ||
        data['format'] != 'arcto-library' ||
        data['version'] != 1 ||
        data['books'] is! List) {
      throw const FormatException('Неподдерживаемый формат библиотеки.');
    }
    String string(dynamic value, int max) {
      if (value is! String || value.length > max) {
        throw const FormatException('Некорректный текст в библиотеке.');
      }
      return value;
    }

    final books = <ImportedBook>[];
    for (final raw in data['books'] as List) {
      if (raw is! Map || raw['chapters'] is! List) {
        throw const FormatException('Некорректная книга в библиотеке.');
      }
      final chapters = <ImportedChapter>[];
      for (final c in raw['chapters'] as List) {
        if (c is! Map) throw const FormatException('Некорректная глава.');
        final progress = c['progress'] ?? 0;
        if (progress is! num ||
            !progress.isFinite ||
            progress < 0 ||
            progress > 1 ||
            c['favorite'] != null && c['favorite'] is! bool) {
          throw const FormatException('Некорректный прогресс главы.');
        }
        chapters.add(ImportedChapter(
            title: string(c['title'], 4096),
            text:
                string(c['text'], maxEntryBytes).replaceAll('[img:', '[image:'),
            favorite: c['favorite'] == true,
            progress: progress.toDouble()));
      }
      books.add(_book(string(raw['title'], 4096),
          string(raw['author'] ?? '', 4096), chapters));
      if (books.length > 1000) {
        throw const FormatException('Слишком много книг.');
      }
    }
    return LibraryImportPreview(
        name: string(data['name'], 4096),
        description: string(data['description'] ?? '', 65536),
        books: books);
  }

  static Uint8List exportZip(LibraryImportPreview preview) {
    final bytes = utf8.encode(jsonEncode({
      'format': 'arcto-library',
      'version': 1,
      'name': preview.name,
      'description': preview.description,
      'books': preview.books.map((b) => b.toMap()).toList()
    }));
    if (bytes.length > maxEntryBytes) {
      throw const FormatException('Библиотека слишком велика для экспорта.');
    }
    final archive = Archive()
      ..addFile(ArchiveFile('manifest.json', bytes.length, bytes));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
}

class _BoundedOutput extends OutputMemoryStream {
  final int limit;
  _BoundedOutput(this.limit);
  void _check(int count) {
    if (count < 0 || length + count > limit) {
      throw const FormatException('Размер распакованного файла превышен.');
    }
  }

  @override
  void writeByte(int value) {
    _check(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _check(length ?? bytes.length);
    super.writeBytes(bytes, length: length);
  }

  @override
  void writeStream(InputStream stream) {
    _check(stream.length);
    super.writeStream(stream);
  }

  @override
  void writeBackReference(int distance, int count) {
    _check(count);
    super.writeBackReference(distance, count);
  }
}
