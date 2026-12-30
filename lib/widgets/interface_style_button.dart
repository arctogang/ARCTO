import 'package:flutter/material.dart';
import '../theme/interface_style.dart';
import 'glass_panel.dart';
import 'startup_shuffle_setting.dart';
import 'reading_backup_setting.dart';

class InterfaceStyleButton extends StatelessWidget {
  const InterfaceStyleButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Настройки',
        icon: const Icon(Icons.tune),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .85),
          backgroundColor: usesGlass(context) ? Colors.transparent : null,
          builder: (context) => ValueListenableBuilder<InterfaceStyle>(
            valueListenable: InterfaceStyleController.preference,
            builder: (context, selected, _) => GlassPanel(
                child: SafeArea(
                    child: SingleChildScrollView(
                        child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Настройки',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 20),
                    Text('Стиль интерфейса',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 16),
                    SegmentedButton<InterfaceStyle>(
                      segments: const [
                        ButtonSegment(
                            value: InterfaceStyle.classic,
                            label: Text('Классический')),
                        ButtonSegment(
                            value: InterfaceStyle.glass, label: Text('Стекло'))
                      ],
                      selected: {selected},
                      onSelectionChanged: (values) async {
                        try {
                          await InterfaceStyleController.preference
                              .select(values.single);
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Не удалось сохранить стиль интерфейса')));
                          }
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    const Text(
                        'Работает в светлой и тёмной теме. Фон читалки остаётся спокойным.'),
                    const Divider(height: 32),
                    const StartupShuffleSetting(),
                    const Divider(height: 32),
                    const ReadingBackupSetting(),
                  ]),
            )))),
          ),
        ),
      );
}
