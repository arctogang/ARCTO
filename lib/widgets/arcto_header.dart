import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../screens/article_screen.dart';

/// Шапка в стиле оформления сайта: заголовок "АРКТОГЕЯ", подзаголовок,
/// ссылка на манифест (ведёт на статью №46 из локальной базы) и
/// проигрыватель "Musi-Pusi-Ошым". Цвета берутся из текущей темы,
/// поэтому карточка корректно реагирует на переключение светлая/тёмная.
class ArctoHeader extends StatelessWidget {
  const ArctoHeader({super.key, this.archive = false});

  final bool archive;

  static const int _manifestArticleId = 46;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final contents = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    archive ? 'Арктогея Олд' : 'АРКТОГЕЯ',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                      color: scheme.onSurface,
                    ),
                  ),
                  Text(
                    archive
                        ? 'архив философского портала'
                        : 'философский портал',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      color: scheme.outline,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              'Beta',
              style: TextStyle(fontSize: 11, color: scheme.outline),
            ),
          ],
        ),
        if (!archive)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: scheme.outline),
          ),
        if (!archive)
          InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      const ArticleScreen(articleId: _manifestArticleId),
                ),
              );
            },
            child: Text(
              'Манифест АРКТОГЕИ',
              style: TextStyle(
                color: scheme.primary,
                decoration: TextDecoration.underline,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (!archive) const SizedBox(height: 6),
        if (!archive) const _MusiPusiRow(),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.primary, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: contents,
      ),
    );
  }
}

class _MusiPusiRow extends StatefulWidget {
  const _MusiPusiRow();

  @override
  State<_MusiPusiRow> createState() => _MusiPusiRowState();
}

class _MusiPusiRowState extends State<_MusiPusiRow> {
  final _player = AudioPlayer();
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.stop();
      setState(() => _playing = false);
    } else {
      await _player.play(AssetSource('audio/musi_pusi.mp3'));
      setState(() => _playing = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return InkWell(
      onTap: _toggle,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
            size: 18,
            color: primary,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Musi-Pusi-Ошым (только для сильных духом)',
              style: TextStyle(
                color: primary,
                decoration: TextDecoration.underline,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
