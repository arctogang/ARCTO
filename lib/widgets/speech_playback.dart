import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'playback_speed_sheet.dart';

class SpeechPlayback {
  static const channel = MethodChannel('arcto/offline_speech');
  static final status = ValueNotifier<Map<Object?, Object?>>(const {});
  static bool _connected = false;

  static void connect() {
    if (_connected || defaultTargetPlatform != TargetPlatform.android) return;
    _connected = true;
    const EventChannel('arcto/offline_speech_events')
        .receiveBroadcastStream()
        .listen((event) {
      if (event is Map) status.value = Map<Object?, Object?>.from(event);
    }, onError: (Object _) {});
  }

  static Future<void> transport(String action, [int? position]) async {
    try {
      await channel.invokeMethod<void>(
          action, position == null ? null : {'position': position});
    } on PlatformException {
      // Playback may have finished before the control was pressed.
    } on MissingPluginException {
      // Speech is available on Android.
    }
  }
}

/// Only saved recordings support time stretching; streaming synthesis is intact.
class SpeechSpeedButton extends StatelessWidget {
  final Map<Object?, Object?> status;
  final Color? foregroundColor;
  const SpeechSpeedButton(
      {super.key, required this.status, this.foregroundColor});

  @override
  Widget build(BuildContext context) {
    if (status['recording'] != true ||
        status['speedAvailable'] == false ||
        (status['duration'] as num? ?? 0) <= 0 ||
        !const ['playing', 'paused'].contains(status['state'])) {
      return const SizedBox.shrink();
    }
    final speed = (status['speed'] as num?)?.toDouble() ?? 1;
    return TextButton(
      style: foregroundColor == null
          ? null
          : TextButton.styleFrom(foregroundColor: foregroundColor),
      onPressed: () => showPlaybackSpeedSheet(context, initialValue: speed,
          onChanged: (value) async {
        await SpeechPlayback.channel.invokeMethod<void>(
            'setSpeed', {'speed': value, 'id': status['id']});
      }),
      child: Tooltip(
          message: 'Скорость воспроизведения',
          child: Text(playbackSpeedLabel(speed))),
    );
  }
}

class SpeechTimeline extends StatefulWidget {
  final Map<Object?, Object?> status;
  final Color? foregroundColor;
  const SpeechTimeline({super.key, required this.status, this.foregroundColor});

  @override
  State<SpeechTimeline> createState() => _SpeechTimelineState();
}

class _SpeechTimelineState extends State<SpeechTimeline> {
  double? _drag;

  String _time(int ms) {
    final seconds = ms ~/ 1000;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.status;
    final duration = p['duration'] as int? ?? 0;
    final position = p['position'] as int? ?? 0;
    final fragment = p['fragment'] as int? ?? 0;
    final fragments = p['fragments'] as int? ?? 0;
    final saving = p['state'] == 'saving';
    final timeline = Row(
      children: [
        if (!saving)
          IconButton(
            color: widget.foregroundColor,
            tooltip:
                duration > 0 ? 'Назад на 10 секунд' : 'Предыдущий фрагмент',
            icon: const Icon(Icons.replay_10),
            onPressed: duration > 0 || fragment > 0
                ? () => SpeechPlayback.transport('back')
                : null,
          ),
        Expanded(
          child: duration > 0
              ? Slider(
                  activeColor: widget.foregroundColor,
                  inactiveColor: widget.foregroundColor?.withValues(alpha: .22),
                  thumbColor: widget.foregroundColor,
                  value: (_drag ?? position.toDouble())
                      .clamp(0.0, duration.toDouble()),
                  max: duration.toDouble(),
                  label: _time((_drag ?? position).round()),
                  semanticFormatterCallback: (value) => _time(value.round()),
                  onChanged: (value) => setState(() => _drag = value),
                  onChangeEnd: (value) {
                    SpeechPlayback.transport('seek', value.round());
                    setState(() => _drag = null);
                  },
                )
              : Text(
                  saving
                      ? 'Подготовка записи: $fragment / $fragments'
                      : 'Фрагмент ${fragments == 0 ? 0 : fragment + 1} / $fragments',
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: widget.foregroundColor),
                ),
        ),
        if (duration > 0)
          Text('${_time((_drag ?? position).round())} / ${_time(duration)}',
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: widget.foregroundColor)),
        if (!saving)
          IconButton(
            color: widget.foregroundColor,
            tooltip:
                duration > 0 ? 'Вперёд на 10 секунд' : 'Следующий фрагмент',
            icon: const Icon(Icons.forward_10),
            onPressed: duration > 0 || fragment + 1 < fragments
                ? () => SpeechPlayback.transport('forward')
                : null,
          ),
      ],
    );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      timeline,
      SpeechSpeedButton(status: p, foregroundColor: widget.foregroundColor),
    ]);
  }
}
