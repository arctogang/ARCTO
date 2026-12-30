import 'dart:io';
import 'dart:typed_data';

import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/widgets/interface_style_button.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _LocalPicker extends FilePicker {
  final Directory folder;
  _LocalPicker(this.folder);
  File? saved;

  @override
  Future<String?> saveFile(
      {String? dialogTitle,
      String? fileName,
      String? initialDirectory,
      FileType type = FileType.any,
      List<String>? allowedExtensions,
      Uint8List? bytes,
      bool lockParentWindow = false}) async {
    saved = await File('${folder.path}/$fileName').writeAsBytes(bytes!);
    return saved!.path;
  }

  @override
  Future<FilePickerResult?> pickFiles(
      {String? dialogTitle,
      String? initialDirectory,
      FileType type = FileType.any,
      List<String>? allowedExtensions,
      Function(FilePickerStatus)? onFileLoading,
      bool allowCompression = false,
      int compressionQuality = 0,
      bool allowMultiple = false,
      bool withData = false,
      bool withReadStream = false,
      bool lockParentWindow = false,
      bool readSequential = false}) async {
    final f = saved!;
    return FilePickerResult([
      PlatformFile(name: 'copy.json', path: f.path, size: await f.length())
    ]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  late _LocalPicker picker;
  final helper = DatabaseHelper.instance;
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    folder = await Directory.systemTemp.createTemp('arcto_ui_marks_');
    await databaseFactory.setDatabasesPath(folder.path);
    picker = _LocalPicker(folder);
    FilePicker.platform = picker;
    await helper.prepareSite(AppSite.arcto);
    await helper.setFavorite(831, true);
    await helper.saveReadingProgress(831, .42);
  });
  tearDownAll(() async {
    await helper.close();
    await folder.delete(recursive: true);
  });
  testWidgets(
      'settings export, import preview, cancel and confirm with a local JSON file',
      (tester) async {
    Future<void> tap(String title) async {
      await tester.ensureVisible(find.text(title));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text(title));
      for (var i = 0; i < 60; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
        if (i >= 4 &&
            (find.byType(LinearProgressIndicator).evaluate().isEmpty ||
                find.byType(AlertDialog).evaluate().isNotEmpty)) {
          break;
        }
      }
      await tester.pump(const Duration(milliseconds: 400));
    }

    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: InterfaceStyleButton())));
    await tester.tap(find.byTooltip('Настройки'));
    await tester.pumpAndSettle();
    await tap('Экспорт');
    expect(find.text('Файл сохранён'), findsOneWidget);
    expect(picker.saved!.path, endsWith('.json'));
    await tap('Готово');
    await tester.runAsync(() async {
      await helper.setFavorite(831, false);
      await (await helper.database)
          .update('articles', {'reading_progress': 0.0}, where: 'id = 831');
    });
    await tap('Импорт');
    expect(find.text('Импортировать данные?'), findsOneWidget);
    await tap('Отмена');
    expect(
        (await tester.runAsync(() => helper.getById(831)))!.favorite, isFalse);
    await tap('Импорт');
    await tap('Импортировать');
    expect(find.text('Импорт завершён'), findsOneWidget);
    await tap('Готово');
    final article = await tester.runAsync(() => helper.getById(831));
    expect(article!.favorite, isTrue);
    expect(article.readingProgress, .42);
    await tester.pumpWidget(const SizedBox());
  });
}
