import 'package:flutter/material.dart';
import '../db/database_helper.dart';
import '../models/foreign_agent_notice.dart';

class ForeignAgentNotice extends StatelessWidget {
  final ForeignAgentRecord? author;
  final bool quotation;
  final List<ForeignAgentRecord> extra;
  final String message;
  final VoidCallback? onClose;
  const ForeignAgentNotice(
      {super.key,
      this.author,
      this.quotation = false,
      this.extra = const [],
      this.message = ForeignAgentNotices.general,
      this.onClose});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final record = author;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.onSurface.withValues(alpha: .21)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline, size: 20, color: scheme.primary),
        const SizedBox(width: 8),
        Expanded(
            child: record == null
                ? Text(message,
                    style: TextStyle(color: scheme.onSurface, height: 1.4))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        SelectableText(
                            quotation
                                ? record.mentionNotice
                                : record.authorNotice,
                            style: TextStyle(
                                color: scheme.onSurface,
                                fontSize: 16,
                                height: 1.45,
                                fontWeight: FontWeight.w600)),
                        for (final item in extra)
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: SelectableText(item.mentionNotice,
                                  style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 16,
                                      height: 1.45))),
                        const SizedBox(height: 8),
                        Text('Офлайн-перечень от ${ForeignAgentNotices.date}',
                            style: TextStyle(
                                color: scheme.onSurfaceVariant, fontSize: 12)),
                      ])),
        if (onClose != null)
          IconButton(
              tooltip: 'Скрыть предупреждение в этой библиотеке',
              onPressed: onClose,
              icon: const Icon(Icons.close, size: 20)),
      ]),
    );
  }
}

/// Save only the general banner preference, independent of article labels.
class LibraryNotice extends StatefulWidget {
  final String library;
  final bool hasAuthors;
  const LibraryNotice(
      {required this.library, required this.hasAuthors, super.key});
  @override
  State<LibraryNotice> createState() => _LibraryNoticeState();
}

class _LibraryNoticeState extends State<LibraryNotice> {
  bool _show = false;
  String get _key => 'notice_hidden_v1:${widget.library}';
  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(LibraryNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.library != widget.library) {
      _show = false;
      _read();
    }
  }

  Future<void> _read() async {
    final key = _key;
    var hidden = false;
    try {
      hidden = await DatabaseHelper.instance.getMeta(key) == '1';
    } catch (_) {
      // If the preference is unavailable keep the notice readable.
    }
    if (mounted && key == _key) setState(() => _show = !hidden);
  }

  Future<void> _dismiss() async {
    final key = _key;
    setState(() => _show = false);
    try {
      await DatabaseHelper.instance.setMeta(key, '1');
    } catch (_) {
      if (!mounted || key != _key) return;
      setState(() => _show = true);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось сохранить настройку')));
    }
  }

  @override
  Widget build(BuildContext context) => !_show
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: ForeignAgentNotice(
              onClose: _dismiss,
              message: widget.hasAuthors
                  ? ForeignAgentNotices.general
                  : ForeignAgentNotices.mentioned));
}
