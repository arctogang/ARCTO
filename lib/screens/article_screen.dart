import 'dart:convert';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import '../theme/archive_theme.dart';
import '../widgets/article_heading.dart';
import '../models/reader_body.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/database_helper.dart';
import '../theme/interface_style.dart';
import '../models/app_site.dart';
import '../models/article.dart';
import '../widgets/reading_progress_bar.dart';
import '../widgets/speech_playback.dart';
import '../widgets/reader_actions_menu.dart';
import '../widgets/glass_panel.dart';
import '../widgets/site_loader.dart';

class ArticleScreen extends StatefulWidget {
  final int articleId;

  const ArticleScreen({super.key, required this.articleId});

  @override
  State<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends State<ArticleScreen>
    with WidgetsBindingObserver {
  static const int _textChunkSize = 12000;
  static final _subheading = RegExp(
      r'^(?:(?:Глава|ГЛАВА|Часть|ЧАСТЬ|Раздел|РАЗДЕЛ) [^\n]{1,94}|[А-ЯЁ][А-ЯЁ0-9 «».,:!?—–-]{5,84})$',
      multiLine: true);
  static final RegExp _imageMarker = RegExp(r'^\[img:(.+)\]$');

  final _scroll = ScrollController();
  final ValueNotifier<double> _progressNotifier = ValueNotifier<double>(0);
  Timer? _saveTimer;
  double _progress = 0;
  Article? _article;
  List<_ArticleBodyBlock> _bodyBlocks = const [];
  double _fontSize = 17;
  bool _archiveReader = false;
  bool _restoredPosition = false;
  bool _restoringPosition = false;
  final _itemKeys = <int, GlobalKey>{};
  Map<String, dynamic>? _lastPosition;

  Map<String, dynamic>? _capturePosition() {
    if (!_archiveReader ||
        !_scroll.hasClients ||
        !_scroll.position.hasContentDimensions) {
      return null;
    }
    final p = _scroll.position;
    final anchor = <String, dynamic>{
      'pixels': p.pixels,
      'fraction': p.maxScrollExtent > 0 ? p.pixels / p.maxScrollExtent : 0,
      'font': _fontSize
    };
    final indices = _itemKeys.keys.toList()..sort();
    for (final index in indices) {
      final box = _itemKeys[index]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final start =
          RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
      if (start + box.size.height > p.pixels + 1) {
        anchor['index'] = index;
        anchor['within'] = box.size.height > 0
            ? ((p.pixels - start) / box.size.height).clamp(0, 1)
            : 0;
        break;
      }
    }
    return anchor;
  }

  void _restorePosition(Map<String, dynamic> anchor, [int attempt = 0]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _restoringPosition = true;
      final box = _itemKeys[(anchor['index'] as num?)?.toInt()]
          ?.currentContext
          ?.findRenderObject();
      final p = _scroll.position;
      final target = box is RenderBox && box.attached
          ? RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset +
              box.size.height * ((anchor['within'] as num?)?.toDouble() ?? 0)
          : ((anchor['pixels'] as num?)?.toDouble() ??
              p.maxScrollExtent *
                  ((anchor['fraction'] as num?)?.toDouble() ?? 0));
      _scroll.jumpTo(target.clamp(0.0, p.maxScrollExtent));
      _restoringPosition = false;
      _lastPosition = _capturePosition();
      if (box == null && attempt < 2) {
        _restorePosition(anchor, attempt + 1);
        WidgetsBinding.instance.scheduleFrame();
      }
    });
  }

  void _changeFont(double delta) {
    final anchor = _capturePosition();
    setState(() => _fontSize = (_fontSize + delta).clamp(12, 28));
    if (anchor != null) _restorePosition(anchor);
  }

  static const _speech = SpeechPlayback.channel;
  String _speechState = 'idle';
  bool _hasRecordingTimeline = false;
  bool _savedSpeech = false;
  bool _audioBusy = false;
  String? _voice;
  List<String> _installedVoices = const [];
  static const _gVoice = 'com.example.arcto.voice.g';

  Future<void> _refreshVoices() async {
    try {
      final result = await _speech
          .invokeMapMethod<String, dynamic>('voices', {'id': widget.articleId});
      final saved =
          await _speech.invokeMethod<bool>('saved', {'id': widget.articleId});
      if (!mounted || result == null) return;
      setState(() {
        _voice = result['selected'] as String?;
        _savedSpeech = saved == true;
        _installedVoices = (result['installed'] as List).cast<String>();
      });
    } on MissingPluginException {
      // Local voice packages are Android-only.
    } on PlatformException {
      // The reader stays available if the voice package cannot be queried.
    }
  }

  Future<void> _selectVoice(String engine) async {
    try {
      await _speech.invokeMethod<void>(
          'selectVoice', {'engine': engine, 'id': widget.articleId});
      await _refreshVoices();
    } on PlatformException catch (error) {
      if (mounted) _reportSpeechError(error.code);
    }
  }

  String _voiceName(String engine) =>
      engine == _gVoice ? 'Дугин · синтез' : 'Дмитрий';

  Iterable<String> _speechChunks(Article article) sync* {
    final opening = article.title.trim();
    for (final text in [opening, ..._bodyBlocks.map((block) => block.text)]) {
      if (text == null || text.isEmpty) continue;
      var start = 0;
      while (start < text.length) {
        var end = math.min(start + 520, text.length);
        if (end < text.length) {
          final sentence = ['. ', '! ', '? ', '\n']
              .map((separator) => text.lastIndexOf(separator, end - 2))
              .reduce(math.max);
          final space = text.lastIndexOf(' ', end - 1);
          if (sentence > start + 140) {
            end = sentence + 1;
          } else if (space > start) {
            end = space + 1;
          } else if ((text.codeUnitAt(end) & 0xfc00) == 0xdc00) {
            end--;
          }
        }
        final chunk = text.substring(start, end).trim();
        if (chunk.isNotEmpty) yield chunk;
        start = end;
      }
    }
  }

  void _onSpeechStatus() {
    if (!mounted) return;
    final event = SpeechPlayback.status.value;
    final current = event['id'] == widget.articleId;
    final state = current ? event['state'] as String : 'idle';
    final hasRecording = current &&
        event['recording'] == true &&
        (event['duration'] as num? ?? 0) > 0;
    if (_speechState != state || _hasRecordingTimeline != hasRecording) {
      setState(() {
        _speechState = state;
        _hasRecordingTimeline = hasRecording;
      });
    }
    if (current && event['saved'] == true) {
      unawaited(_refreshVoices());
      _speechNotice('Озвучка сохранена на устройстве.');
    }
    if (current && event['error'] is String) {
      _reportSpeechError(event['error'] as String);
    }
  }

  Future<void> _exportSpeech(Article article) async {
    if (_audioBusy) return;
    setState(() => _audioBusy = true);
    try {
      final saved = await _speech.invokeMethod<bool>(
          'export', {'id': article.id, 'title': article.title});
      if (mounted && saved == true) _speechNotice('Файл WAV сохранён.');
    } on PlatformException catch (error) {
      if (mounted) _reportSpeechError(error.code);
    } finally {
      if (mounted) setState(() => _audioBusy = false);
    }
  }

  void _reportSpeechError(String code) {
    _speechNotice(switch (code) {
      'voice_missing' => 'Установите отдельный пакет офлайн-голоса.',
      'voice_unavailable' => 'Не удалось запустить выбранный голос.',
      'audio_focus' => 'Другое приложение сейчас использует звук.',
      'timeout' => 'Движок озвучки не ответил.',
      'save_failed' => 'Не удалось сохранить озвучку.',
      'audio_file' => 'Не удалось открыть запись.',
      'export_failed' => 'Не удалось сохранить файл WAV.',
      _ => 'Не удалось запустить озвучку.',
    });
  }

  Future<void> _speechCommand(String action, [Article? article]) async {
    try {
      await _speech.invokeMethod<void>(
          action,
          article == null
              ? null
              : {
                  'id': article.id,
                  'title': article.title,
                  'chunks': _savedSpeech && action == 'start'
                      ? []
                      : _speechChunks(article).toList(),
                });
    } on PlatformException catch (error) {
      if (mounted) _reportSpeechError(error.code);
    } on MissingPluginException {
      if (mounted) _speechNotice('Офлайн-озвучка доступна в Android.');
    }
  }

  Widget _speechControls(Article article, Color foreground) {
    final idle = _speechState == 'idle';
    final paused = _speechState == 'paused';
    return Row(
      children: [
        if (_speechState == 'saving')
          Expanded(
              child: Text('Сохранение озвучки',
                  style: TextStyle(color: foreground)))
        else
          Flexible(
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: foreground),
              onPressed: idle
                  ? () => _speechCommand('start', article)
                  : () => _speechCommand(paused ? 'resume' : 'pause'),
              icon: Icon(idle
                  ? Icons.headphones
                  : paused
                      ? Icons.play_arrow
                      : Icons.pause),
              label: Text(idle
                  ? (_savedSpeech ? 'Запись' : 'Слушать')
                  : paused
                      ? 'Продолжить'
                      : 'Пауза'),
            ),
          ),
        if (idle && _voice != null)
          Flexible(
            child: PopupMenuButton<String>(
              tooltip: 'Выбрать голос',
              initialValue: _voice,
              onSelected: _selectVoice,
              itemBuilder: (_) => [
                for (final voice in _installedVoices)
                  PopupMenuItem(value: voice, child: Text(_voiceName(voice))),
              ],
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(_voiceName(_voice!),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: foreground)),
              ),
            ),
          ),
        if (idle && _voice != null)
          IconButton(
            color: foreground,
            tooltip: _savedSpeech ? 'Экспорт WAV' : 'Сохранить озвучку',
            icon:
                Icon(_savedSpeech ? Icons.ios_share : Icons.download_outlined),
            onPressed: _audioBusy
                ? null
                : _savedSpeech
                    ? () => _exportSpeech(article)
                    : () => _speechCommand('save', article),
          ),
        if (!idle)
          IconButton(
            color: foreground,
            onPressed: () => _speechCommand('stop'),
            tooltip: 'Остановить озвучку',
            icon: const Icon(Icons.stop),
          ),
      ],
    );
  }

  void _speechNotice(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    if (defaultTargetPlatform == TargetPlatform.android) {
      SpeechPlayback.connect();
      SpeechPlayback.status.addListener(_onSpeechStatus);
      final active = SpeechPlayback.status.value;
      if (active['id'] == widget.articleId) {
        _speechState = active['state'] as String;
        _hasRecordingTimeline = active['recording'] == true &&
            (active['duration'] as num? ?? 0) > 0;
      }
      unawaited(_refreshVoices());
    }
    _load();
  }

  Future<void> _load() async {
    final a = await DatabaseHelper.instance.getById(widget.articleId);
    if (a == null || !mounted) return;
    unawaited(DatabaseHelper.instance.markOpened(a.id));

    // Делим гигантские тексты на умеренные блоки один раз при открытии.
    // В проекте есть статьи >1 млн символов; единый SelectableText для них
    // создаёт очень тяжёлый layout и selection tree.
    final body = readerBody(a);
    final blocks = body.length > 80000
        ? await compute(_parseBody, body)
        : _parseBody(body);
    if (!mounted) return;
    Map<String, dynamic>? savedPosition;
    if ((_archiveReader || a.site == AppSite.ft) && !_restoredPosition) {
      _restoredPosition = true;
      try {
        final raw =
            await DatabaseHelper.instance.getMeta('reader_position_v1:${a.id}');
        if (raw == null &&
            a.site == AppSite.ft &&
            a.readingProgress > 0 &&
            a.readingProgress < 1) {
          savedPosition = {'fraction': a.readingProgress};
        } else if (raw != null) {
          savedPosition = Map<String, dynamic>.from(jsonDecode(raw) as Map);
          _fontSize =
              ((savedPosition['font'] as num?)?.toDouble() ?? 17).clamp(12, 28);
        }
      } catch (_) {
        /* A missing/corrupt optional anchor never blocks reading. */
      }
      if (!mounted) return;
    }
    final savedProgress = math.max(_progress, a.readingProgress);

    setState(() {
      _article = a;
      _bodyBlocks = blocks;
      _progress = savedProgress;
    });
    _progressNotifier.value = savedProgress;
    if (savedPosition != null) _restorePosition(savedPosition);
  }

  static List<_ArticleBodyBlock> _parseBody(String text) {
    final result = <_ArticleBodyBlock>[];
    final buffer = StringBuffer();
    var bufferedLength = 0;

    void flushBuffer() {
      if (bufferedLength == 0) return;
      final value = buffer.toString().trim();
      if (value.isNotEmpty) {
        result.add(_ArticleBodyBlock.text(value));
      }
      buffer.clear();
      bufferedLength = 0;
    }

    void addLongLine(String line) {
      var start = 0;
      while (start < line.length) {
        var end = math.min(start + _textChunkSize, line.length);
        if (end < line.length) {
          final space = line.lastIndexOf(' ', end);
          if (space > start + (_textChunkSize ~/ 2)) {
            end = space + 1;
          }
        }
        final chunk = line.substring(start, end).trim();
        if (chunk.isNotEmpty) result.add(_ArticleBodyBlock.text(chunk));
        start = end;
      }
    }

    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      final match = _imageMarker.firstMatch(trimmed);
      if (match != null) {
        flushBuffer();
        result
            .add(_ArticleBodyBlock.image(_resolveImageAsset(match.group(1)!)));
        continue;
      }

      if (line.length > _textChunkSize) {
        flushBuffer();
        addLongLine(line);
        continue;
      }

      if (bufferedLength + line.length + 1 > _textChunkSize) {
        flushBuffer();
      }
      buffer.writeln(line);
      bufferedLength += line.length + 1;
    }
    flushBuffer();
    return result;
  }

  static String _resolveImageAsset(String fileName) {
    final clean = fileName.trim();
    return clean.startsWith('assets/')
        ? clean
        : 'assets/images/articles/$clean';
  }

  void _onScroll() {
    if (_restoringPosition ||
        _article == null ||
        !_scroll.hasClients ||
        !_scroll.position.hasContentDimensions) {
      return;
    }

    final position = _scroll.position;
    final next = position.maxScrollExtent <= 0
        ? 1.0
        : (position.pixels / position.maxScrollExtent).clamp(0.0, 1.0);
    if (_archiveReader) {
      _lastPosition = _capturePosition();
      _saveTimer ??= Timer(const Duration(milliseconds: 700), () {
        _saveTimer = null;
        unawaited(_persist());
      });
    }
    if (next <= _progress) return;

    // Не вызываем setState на каждом пикселе прокрутки. Перестраивается только
    // маленький progress bar в AppBar через ValueNotifier.
    _progress = next;
    _progressNotifier.value = next;

    // Снижаем частоту SQLite-записей; финальное значение всё равно сохраняется
    // при уходе со страницы/сворачивании приложения.
    _saveTimer ??= Timer(const Duration(milliseconds: 700), () {
      _saveTimer = null;
      unawaited(_persist());
    });
  }

  Future<void> _persist({bool notify = false}) async {
    if (_article == null) return;
    final anchor = _capturePosition() ?? _lastPosition;
    try {
      await DatabaseHelper.instance
          .saveReadingProgress(widget.articleId, _progress);
      if (anchor != null) {
        await DatabaseHelper.instance.setMeta(
            'reader_position_v1:${widget.articleId}', jsonEncode(anchor));
      }
      if (notify) DatabaseHelper.instance.notifyUserStateChanged();
    } catch (error) {
      debugPrint('Не удалось сохранить прогресс: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось сохранить прогресс чтения')),
        );
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_persist());
  }

  @override
  void dispose() {
    SpeechPlayback.status.removeListener(_onSpeechStatus);
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    unawaited(_persist(notify: true));
    _progressNotifier.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _copyArticle() async {
    final a = _article;
    if (a == null) return;
    final meta = [a.author, a.source, a.year].where((s) => s.isNotEmpty);
    final body = a.text
        .split('\n')
        .where((line) => !_imageMarker.hasMatch(line.trim()))
        .join('\n');
    await Clipboard.setData(ClipboardData(
      text: [a.title, meta.join(' · '), '', body, '', a.url]
          .where((s) => s.isNotEmpty)
          .join('\n'),
    ));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Текст скопирован')),
    );
  }

  Future<void> _toggleFavorite() async {
    final a = _article;
    if (a == null) return;
    final newValue = !a.favorite;
    await DatabaseHelper.instance.setFavorite(a.id, newValue);
    await _load();
  }

  List<ReaderActionItem> _readerActions() => [
        ReaderActionItem(
            ReaderAction.smallerText, Icons.text_decrease, 'Уменьшить текст',
            enabled: _fontSize > 12),
        ReaderActionItem(
            ReaderAction.largerText, Icons.text_increase, 'Увеличить текст',
            enabled: _fontSize < 28),
        ReaderActionItem(
            ReaderAction.favorite,
            _article?.favorite == true ? Icons.bookmark : Icons.bookmark_border,
            _article?.favorite == true
                ? 'Убрать из избранного'
                : 'В избранное'),
        const ReaderActionItem(
            ReaderAction.copy, Icons.copy_all, 'Копировать текст'),
        ReaderActionItem(
            ReaderAction.listen,
            _speechState == 'paused'
                ? Icons.play_arrow
                : _speechState == 'idle'
                    ? Icons.headphones
                    : Icons.pause,
            switch (_speechState) {
              'idle' => _savedSpeech ? 'Слушать запись' : 'Слушать',
              'paused' => 'Продолжить озвучку',
              'saving' => 'Подготовка записи',
              _ => 'Пауза озвучки',
            },
            enabled: _speechState != 'saving'),
        const ReaderActionItem(
            ReaderAction.start, Icons.vertical_align_top, 'К началу статьи'),
      ];

  Future<void> _readerAction(ReaderAction action) async {
    if (!mounted || _article == null) return;
    switch (action) {
      case ReaderAction.smallerText:
        _changeFont(-1);
      case ReaderAction.largerText:
        _changeFont(1);
      case ReaderAction.favorite:
        await _toggleFavorite();
      case ReaderAction.copy:
        await _copyArticle();
      case ReaderAction.listen:
        if (_speechState == 'saving') return;
        await _speechCommand(
            _speechState == 'idle'
                ? 'start'
                : _speechState == 'paused'
                    ? 'resume'
                    : 'pause',
            _speechState == 'idle' ? _article : null);
      case ReaderAction.start:
        if (!_scroll.hasClients) return;
        if (MediaQuery.disableAnimationsOf(context)) {
          _scroll.jumpTo(0);
        } else {
          await _scroll.animateTo(0,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic);
        }
    }
  }

  int _contentCacheWidth(BuildContext context) {
    final media = MediaQuery.of(context);
    final logicalWidth = math.max(320.0, media.size.width - 40);
    return (logicalWidth * media.devicePixelRatio)
        .round()
        .clamp(480, 1800)
        .toInt();
  }

  Widget _buildHeader(
    BuildContext context,
    Article article,
    ColorScheme colorScheme,
  ) {
    final cacheWidth = _contentCacheWidth(context);
    return ArticleHeading(
        article: article,
        cover: article.coverImage.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    article.coverImage,
                    fit: BoxFit.cover,
                    cacheWidth: cacheWidth,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ));
  }

  Widget _buildBodyBlock(
    BuildContext context,
    _ArticleBodyBlock block,
    Color textColor,
  ) {
    if (block.imageAsset != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: GestureDetector(
          onTap: () => _openImage(context, block.imageAsset!),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              block.imageAsset!,
              fit: BoxFit.contain,
              cacheWidth: _contentCacheWidth(context),
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      );
    }

    final text = block.text ?? '';
    // Keep selection continuous, including all original line breaks.
    final headings = _subheading.allMatches(text);
    final spans = <TextSpan>[];
    var start = 0;
    for (final m in headings) {
      if (m.start > start) {
        spans.add(TextSpan(text: text.substring(start, m.start)));
      }
      spans.add(TextSpan(
          text: m[0],
          style: TextStyle(
              fontSize: _fontSize + 3,
              height: 1.55,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary)));
      start = m.end;
    }
    if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
    return SelectableText.rich(
      TextSpan(children: spans),
      style: TextStyle(
          fontFamily: usesArchive(context) ? 'Literata' : null,
          fontSize: usesArchive(context) ? _fontSize + 2 : _fontSize,
          height: 1.6,
          color: textColor),
    );
  }

  void _openImage(BuildContext context, String asset) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.black87,
            foregroundColor: Colors.white,
          ),
          body: InteractiveViewer(
            minScale: 1,
            maxScale: 6,
            child: Center(
              child: Image.asset(asset, filterQuality: FilterQuality.high),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, AppSite site, Color outline) {
    return Padding(
      padding: const EdgeInsets.only(top: 32, bottom: 16),
      child: Center(
        child: Text(
          switch (site) {
            AppSite.arcto => 'АРКТОГЕЯ · ОФЛАЙН',
            AppSite.lenin => ':ЛЕНИН: OFFLINE',
            AppSite.golovin => 'ЕВГЕНИЙ ГОЛОВИН OFFLINE',
            AppSite.rossia3 => 'РОССИЯ-3 OFFLINE',
            AppSite.plato => 'ΠΛΑΤΩΝ OFFLINE',
            AppSite.dugin4pt => 'ЧЕТВЕРТАЯ ПОЛИТИЧЕСКАЯ ТЕОРИЯ OFFLINE',
            AppSite.nbf => 'ЧЕРНЫЙ ФРОНТ · ТРАДИЦИЯ И РЕВОЛЮЦИЯ',
            AppSite.bu3 => 'БОЕВОЙ УСТАВ · ЧАСТЬ 3 · ВЗВОД, ОТДЕЛЕНИЕ, ТАНК',
            AppSite.elements => 'ЭЛЕМЕНТЫ · ЕВРАЗИЙСКОЕ ОБОЗРЕНИЕ',
            AppSite.med => 'МЕЖДУНАРОДНОЕ ЕВРАЗИЙСКОЕ ДВИЖЕНИЕ',
            AppSite.barsuk => 'БАРСУК · ЖУРНАЛ ДЛЯ ДЕТЕЙ',
            AppSite.eown => 'END OF THE WORLD NEWS',
            AppSite.urrealist => 'UR-REALIST RECORDS',
            AppSite.apmw => 'AGAINST POST-MODERN WORLD · ЗВЕНИГОРОД',
            AppSite.ft => 'ФИЛОСОФИЯ ТРАДИЦИОНАЛИЗМА · 2002',
          },
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            color: outline,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final article = _article;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glass = usesGlass(context);
    final archive = usesArchive(context);
    _archiveReader = archive || _article?.site == AppSite.ft;
    final site = SiteController.current.value;
    final toolbarForeground = glass
        ? colorScheme.onSurface
        : Theme.of(context).appBarTheme.foregroundColor ??
            colorScheme.onSurface;
    final speechStatus = SpeechPlayback.status.value;
    final recording = speechStatus['id'] == widget.articleId &&
        speechStatus['recording'] == true &&
        (speechStatus['duration'] as num? ?? 0) > 0;
    final textScale =
        (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 3.0);

    // Isolate the page from illustrated backgrounds and site-specific surfaces.
    final paper = isDark ? const Color(0xff242423) : const Color(0xfff7f4ed);
    final ink = isDark ? const Color(0xffdfdcd4) : const Color(0xff393631);
    final pageColors = colorScheme.copyWith(
      surface: paper,
      onSurface: ink,
      primary: Color.lerp(colorScheme.primary, ink, .6),
      onSurfaceVariant: Color.lerp(ink, paper, .18),
      outline: Color.lerp(ink, paper, .28),
      outlineVariant: Color.lerp(ink, paper, .8),
    );
    final content = article == null
        ? const Center(child: SiteLoader())
        : ListView.builder(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            scrollCacheExtent: const ScrollCacheExtent.pixels(800),
            addAutomaticKeepAlives: false,
            itemCount: _bodyBlocks.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return KeyedSubtree(
                    key: _itemKeys.putIfAbsent(index, () => GlobalKey()),
                    child: _buildHeader(context, article, pageColors));
              }
              if (index == _bodyBlocks.length + 1) {
                return KeyedSubtree(
                    key: _itemKeys.putIfAbsent(index, () => GlobalKey()),
                    child: _buildFooter(context, site, pageColors.outline));
              }
              return KeyedSubtree(
                  key: _itemKeys.putIfAbsent(index, () => GlobalKey()),
                  child: _buildBodyBlock(context, _bodyBlocks[index - 1], ink));
            },
          );

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        backgroundColor: glass ? colorScheme.surface : null,
        surfaceTintColor: glass ? Colors.transparent : null,
        bottom: PreferredSize(
          preferredSize:
              Size.fromHeight((article == null || _speechState == 'idle'
                      ? 82.0
                      : recording
                          ? 178.0
                          : 130.0) +
                  (textScale - 1) * 40),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (article != null)
                  GlassPanel(
                    radius: 24,
                    blur: false,
                    child: Column(children: [
                      _speechControls(article, toolbarForeground),
                      if (_speechState != 'idle')
                        ValueListenableBuilder(
                          valueListenable: SpeechPlayback.status,
                          builder: (_, value, __) => SpeechTimeline(
                              status: value,
                              foregroundColor: toolbarForeground),
                        ),
                    ]),
                  ),
                ValueListenableBuilder<double>(
                  valueListenable: _progressNotifier,
                  builder: (_, value, __) => ReadingProgressBar(
                      value: value, foregroundColor: toolbarForeground),
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Уменьшить шрифт',
            icon: const Icon(Icons.text_decrease),
            onPressed: () => _changeFont(-1),
          ),
          IconButton(
            tooltip: 'Увеличить шрифт',
            icon: const Icon(Icons.text_increase),
            onPressed: () => _changeFont(1),
          ),
          if (article != null)
            IconButton(
              tooltip: 'Копировать текст',
              icon: const Icon(Icons.copy_all),
              onPressed: _copyArticle,
            ),
          if (article != null)
            IconButton(
              tooltip:
                  article.favorite ? 'Убрать из избранного' : 'В избранное',
              icon: Icon(
                article.favorite ? Icons.bookmark : Icons.bookmark_border,
              ),
              onPressed: _toggleFavorite,
            ),
          if (article != null)
            ReaderActionsMenuButton(
                items: _readerActions,
                updates: SpeechPlayback.status,
                onSelected: _readerAction),
        ],
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.depth == 0 &&
              notification is OverscrollNotification &&
              notification.dragDetails != null) {
            _onScroll();
          }
          return false;
        },
        child: Theme(
          data: Theme.of(context).copyWith(colorScheme: pageColors),
          child: ColoredBox(
            key: const ValueKey('reader-paper'),
            color: paper,
            child: archive
                ? Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: content))
                : content,
          ),
        ),
      ),
    );
  }
}

class _ArticleBodyBlock {
  final String? text;
  final String? imageAsset;

  const _ArticleBodyBlock._({this.text, this.imageAsset});

  const _ArticleBodyBlock.text(String value)
      : this._(text: value, imageAsset: null);

  const _ArticleBodyBlock.image(String value)
      : this._(text: null, imageAsset: value);
}
