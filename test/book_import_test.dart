import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arcto_reader_app/services/book_import_service.dart';
import 'package:arcto_reader_app/models/user_library.dart';

Uint8List zip(Map<String, String> entries) {
  final a = Archive();
  entries.forEach((name, text) {
    final b = utf8.encode(text);
    a.addFile(ArchiveFile(name, b.length, b));
  });
  return Uint8List.fromList(ZipEncoder().encode(a));
}

Uint8List fb2() =>
    Uint8List.fromList(utf8.encode('''<?xml version="1.0" encoding="utf-8"?>
<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0"><description><title-info><book-title>Книга</book-title><author><first-name>Иван</first-name><last-name>Автор</last-name></author></title-info></description>
<body><section><title><p>Начало</p></title><p>До <strong>вложения</strong>.</p><section><title><p>Внутри</p></title><p>Середина</p></section><p>После</p></section></body><body name="notes"><section><p>Примечание 1</p></section></body></FictionBook>'''));

void main() {
  test('reject ZIP lying about expanded size during inflation', () {
    final bytes = zip({'manifest.json': 'x' * 10000});
    final view = ByteData.sublistView(bytes);
    for (var i = 0; i + 46 < bytes.length; i++) {
      if (view.getUint32(i, Endian.little) == 0x02014b50) {
        view.setUint32(i + 24, 1, Endian.little);
      }
    }
    expect(
        () => BookImportService.parse('bad.zip', bytes), throwsFormatException);
  });
  test('ZIP preserves favorite and progress', () {
    const p = LibraryImportPreview(name: 'State', books: [
      ImportedBook(fingerprint: '', title: 'Book', chapters: [
        ImportedChapter(
            title: 'Chapter', text: 'Text', favorite: true, progress: 0.75)
      ])
    ]);
    final chapter =
        BookImportService.parse('state.zip', BookImportService.exportZip(p))
            .books
            .single
            .chapters
            .single;
    expect(chapter.favorite, isTrue);
    expect(chapter.progress, 0.75);
  });
  test('empty library can be exported and imported', () {
    final bytes = BookImportService.exportZip(
        const LibraryImportPreview(name: 'Empty', books: []));
    expect(BookImportService.parse('empty.zip', bytes).books, isEmpty);
  });
  test('EPUB preserves line breaks, named entities, and heading-only text', () {
    final bytes = zip({
      'META-INF/container.xml':
          '<container><rootfile full-path="book.opf"/></container>',
      'book.opf':
          '<package><metadata><title>Test</title></metadata><manifest><item id="a" href="a.xhtml"/></manifest><spine><itemref idref="a"/></spine></package>',
      'a.xhtml':
          '<html><body><h1>Heading</h1><p>Line one<br/>Line&nbsp;two &mdash; end</p><h2>Heading only</h2></body></html>',
    });
    final chapters =
        BookImportService.parse('test.epub', bytes).books.single.chapters;
    expect(chapters.first.text, 'Line one\nLine two — end');
    expect(chapters.last.text, 'Heading only');
  });
  test('FB2 nested sections preserve text before and after children and notes',
      () {
    final p = BookImportService.parse('book.fb2', fb2());
    expect(p.books.single.author, 'Иван Автор');
    expect(p.books.single.chapters.map((c) => c.text).toList(),
        ['До вложения.', 'Середина', 'После', 'Примечание 1']);
  });
  test('EPUB follows spine and splits headings with namespaces', () {
    final bytes = zip({
      'META-INF/container.xml':
          '<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
      'OPS/book.opf':
          '<package xmlns:dc="urn:dc"><metadata><dc:title>Title</dc:title><dc:creator>Author</dc:creator></metadata><manifest><item id="a" href="a.xhtml"/><item id="b" href="b.xhtml"/></manifest><spine><itemref idref="b"/><itemref idref="a"/></spine></package>',
      'OPS/a.xhtml':
          '<html xmlns="http://www.w3.org/1999/xhtml"><body><h1>A</h1><p>Third</p></body></html>',
      'OPS/b.xhtml':
          '<html><body><h1>B</h1><p>First <em>text</em></p><h2>Second</h2><p>Next</p><img src="x.png"/></body></html>',
    });
    final p = BookImportService.parse('book.epub', bytes);
    expect(p.books.single.chapters.map((c) => c.title).toList(),
        ['B', 'Second', 'A']);
    expect(p.books.single.chapters.first.text, 'First text');
    expect(p.warnings, isNotEmpty);
  });
  test('portable ZIP roundtrip keeps fingerprint and content', () {
    final p = BookImportService.parse('book.fb2', fb2());
    final again =
        BookImportService.parse('library.zip', BookImportService.exportZip(p));
    expect(again.books.single.fingerprint, p.books.single.fingerprint);
    expect(again.books.single.toMap(), p.books.single.toMap());
  });
  test('reject malformed and unsafe archives and unknown formats', () {
    expect(
        () =>
            BookImportService.parse('bad.epub', Uint8List.fromList([1, 2, 3])),
        throwsFormatException);
    expect(
        () =>
            BookImportService.parse('bad.zip', zip({'../manifest.json': '{}'})),
        throwsFormatException);
    expect(
        () => BookImportService.parse(
            'bad.zip',
            zip({
              'manifest.json': '{"format":"other","version":1,"books":[]}'
            })),
        throwsFormatException);
    expect(() => BookImportService.parse('book.pdf', fb2()),
        throwsFormatException);
  });
  test('reject custom XML entities', () {
    expect(
        () => BookImportService.parse(
            'bad.fb2',
            Uint8List.fromList(
                utf8.encode('<!DOCTYPE x [<!ENTITY a "b">]><FictionBook/>'))),
        throwsFormatException);
  });
}
