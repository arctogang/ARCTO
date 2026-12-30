import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../services/reading_backup.dart';

class ReadingBackupSetting extends StatefulWidget {
  const ReadingBackupSetting({super.key});
  @override
  State<ReadingBackupSetting> createState() => _ReadingBackupSettingState();
}

class _ReadingBackupSettingState extends State<ReadingBackupSetting> {
  bool _busy = false;

  Future<bool> _dialog(String title, String message, {String? confirm}) async {
    if (!mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            scrollable: true,
            content: Text(message),
            actions: [
              if (confirm != null)
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Отмена')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(confirm ?? 'Готово')),
            ],
          ),
        ) ??
        false;
  }

  String _counts(ReadingBackup backup) =>
      'В избранном — ${backup.favorites}\nС прогрессом чтения — ${backup.started}';

  Future<void> _export() async {
    final backup = await ReadingBackup.collect(DatabaseHelper.instance);
    if (!mounted) return;
    if (backup.count == 0) {
      await _dialog('Пока нечего сохранять',
          'Добавьте статью в избранное или начните читать.');
      return;
    }
    final bytes = await compute(_encode, backup);
    if (!mounted) return;
    final date =
        DateTime.now().toIso8601String().substring(0, 19).replaceAll(':', '-');
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Сохранить избранное и прогресс',
      fileName: 'Arcto-$date.json',
      type: FileType.custom,
      allowedExtensions: ['json'],
      bytes: bytes,
    );
    if (path != null) await _dialog('Файл сохранён', _counts(backup));
  }

  static Uint8List _encode(ReadingBackup backup) => backup.encode();

  Future<void> _import() async {
    final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        allowMultiple: false,
        withData: false);
    if (result == null || !mounted) return;
    final selected = result.files.single;
    if (selected.size > ReadingBackup.maxBytes) throw ReadingBackup.tooLarge;
    var bytes = selected.bytes;
    if (bytes == null && selected.path != null) {
      final file = File(selected.path!);
      if (await file.length() > ReadingBackup.maxBytes) {
        throw ReadingBackup.tooLarge;
      }
      bytes = await file.readAsBytes();
    }
    if (bytes == null) throw const FileSystemException();
    final backup = await compute(ReadingBackup.decode, bytes);
    if (backup.count == 0) {
      await _dialog('Пустой файл', 'В файле нет отметок для импорта.');
      return;
    }
    final books = backup.hasBooks
        ? '\n\nДля своих книг сначала загрузите библиотеки из ZIP под прежними названиями.'
        : '';
    final ok = await _dialog('Импортировать данные?',
        '${_counts(backup)}\n\nИзбранное объединится. Для каждого текста сохранится больший процент прочитанного.$books',
        confirm: 'Импортировать');
    if (!ok || !mounted) return;
    final stats = await backup.restore(DatabaseHelper.instance);
    final skipped = stats.skipped == 0
        ? ''
        : '\nПропущено — ${stats.skipped}\n\nДля этих текстов нет однозначного совпадения. Проверьте названия библиотек и наличие книг, затем повторите импорт.';
    await _dialog('Импорт завершён',
        'Обновлено — ${stats.changed}\nБез изменений — ${stats.unchanged}$skipped');
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on FormatException catch (e) {
      await _dialog('Ошибка файла', e.message);
    } catch (_) {
      await _dialog('Не удалось перенести данные',
          'Проверьте доступ к файлу и свободное место на устройстве.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Избранное и прогресс чтения',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
                'Один файл JSON для всех библиотек. Свои книги можно сохранить отдельно в ZIP.'),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 6, children: [
              OutlinedButton.icon(
                  onPressed: _busy ? null : () => _run(_export),
                  icon: const Icon(Icons.file_upload_outlined),
                  label: const Text('Экспорт')),
              OutlinedButton.icon(
                  onPressed: _busy ? null : () => _run(_import),
                  icon: const Icon(Icons.file_download_outlined),
                  label: const Text('Импорт')),
            ]),
            if (_busy) const LinearProgressIndicator(),
          ]);
}
