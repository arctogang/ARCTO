import 'package:flutter/material.dart';

class ReadingProgressBar extends StatelessWidget {
  final double value;
  final String label;
  final Color? foregroundColor;
  const ReadingProgressBar(
      {super.key,
      required this.value,
      this.label = 'Прочитано',
      this.foregroundColor});

  @override
  Widget build(BuildContext context) {
    final progress = value.clamp(0.0, 1.0);
    // Only show 100% when the end was actually reached.
    final percent = (progress * 100).floor();
    return Semantics(
      label: label,
      value: '$percent%',
      child: Row(children: [
        Expanded(
            child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            color: foregroundColor,
            minHeight: 5,
            backgroundColor: foregroundColor?.withValues(alpha: .22) ??
                Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        )),
        const SizedBox(width: 10),
        Text('$percent%',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: foregroundColor)),
      ]),
    );
  }
}
