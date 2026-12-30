import 'package:flutter/material.dart';

import '../main.dart';
import 'interface_style_button.dart';

/// Кнопка переключения светлой/тёмной темы. Использует глобальный
/// [ThemeController] из main.dart, работает на любой вкладке.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, mode, _) {
        return Row(mainAxisSize: MainAxisSize.min, children: [
          const InterfaceStyleButton(),
          IconButton(
            tooltip: mode == ThemeMode.dark
                ? 'Включить светлую тему'
                : 'Включить тёмную тему',
            icon: Icon(
                mode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode),
            onPressed: ThemeController.toggle,
          )
        ]);
      },
    );
  }
}
