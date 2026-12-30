import 'package:flutter/material.dart';

import '../models/startup_shuffle.dart';

class StartupShuffleSetting extends StatefulWidget {
  final StartupShufflePreference? preference;
  const StartupShuffleSetting({super.key, this.preference});

  @override
  State<StartupShuffleSetting> createState() => _StartupShuffleSettingState();
}

class _StartupShuffleSettingState extends State<StartupShuffleSetting> {
  bool _saving = false;
  StartupShufflePreference get _preference =>
      widget.preference ?? StartupShuffle.preference;

  Future<void> _change(bool enabled) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _preference.select(enabled);
      StartupShuffle.active.value = enabled;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Не удалось сохранить настройку запуска'),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: _preference,
        builder: (context, enabled, _) => SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Случайный порядок при запуске'),
          subtitle: Text(enabled
              ? 'Каждый новый запуск перемешивает статьи на главной. '
                  'Ручную сортировку можно выбрать кнопкой вверху.'
              : 'При запуске используется сохранённая сортировка. '
                  'Включите, чтобы начинать со случайных статей.'),
          value: enabled,
          onChanged: _saving ? null : _change,
        ),
      );
}
