import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/physics.dart';

import '../theme/arcto_motion.dart';

/// Open UI / Alfread 0156: direct horizontal manipulation with a cancellable
/// threshold. This toggles a bookmark; it never deletes or dismisses an article.
class FavoriteSwipe extends StatefulWidget {
  final int articleId;
  final bool favorite;
  final bool enabled;
  final Future<void> Function(bool) onChanged;
  final Widget Function(bool favorite, bool busy) builder;
  const FavoriteSwipe(
      {super.key,
      required this.articleId,
      required this.favorite,
      required this.onChanged,
      required this.builder,
      this.enabled = true});

  @override
  State<FavoriteSwipe> createState() => _FavoriteSwipeState();
}

class _FavoriteSwipeState extends State<FavoriteSwipe>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // A row can disappear from Favorites before its database write completes.
  // Lock by article rather than only by the lifetime of a particular row.
  static final _pending = <int>{};
  late bool _favorite = widget.favorite;
  bool _busy = false;
  late final AnimationController _offset;
  bool _dragging = false;
  bool _pointerCancelled = false;
  bool _reducedMotion = false;
  double _width = 1;
  int _motionVersion = 0;

  @override
  void initState() {
    super.initState();
    _offset = AnimationController.unbounded(vsync: this);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion && !_dragging) _resetMotion();
  }

  void _resetMotion() {
    _pointerCancelled = true;
    _motionVersion++;
    _offset.stop();
    _offset.value = 0;
    _dragging = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _resetMotion();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _offset.dispose();
    super.dispose();
  }

  void _interrupt() {
    _motionVersion++;
    _offset.stop();
  }

  void _returnHome([double velocity = 0]) {
    final version = ++_motionVersion;
    _offset.stop();
    if (_reducedMotion || _offset.value.abs() < .25) {
      _offset.value = 0;
      return;
    }
    // Keep the release position/velocity. A new touch can interrupt this spring.
    var releaseVelocity = velocity.clamp(-1600.0, 1600.0);
    if (releaseVelocity * _offset.value < 0) {
      final limit = _offset.value.abs() * 20;
      releaseVelocity = releaseVelocity.clamp(-limit, limit);
    }
    _offset
        .animateWith(SpringSimulation(
            ArctoMotion.swipeSpring, _offset.value, 0, releaseVelocity,
            tolerance: const Tolerance(distance: .25, velocity: 2)))
        .whenCompleteOrCancel(() {
      if (mounted && version == _motionVersion && !_dragging) {
        _offset.value = 0;
      }
    });
  }

  void _dragEnd(DragEndDetails details) {
    if (_pointerCancelled) {
      _cancelDrag();
      return;
    }
    _dragging = false;
    final distance = _offset.value;
    final velocity = details.primaryVelocity ?? 0;
    final reversing = velocity * distance < 0 && velocity.abs() > 150;
    final commit = !reversing &&
        (distance.abs() >= _width * .35 ||
            (distance.abs() >= 32 && velocity.abs() >= 800));
    _returnHome(velocity);
    if (commit) _toggle();
  }

  void _cancelDrag() {
    _dragging = false;
    _returnHome();
  }

  @override
  void didUpdateWidget(covariant FavoriteSwipe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.articleId != oldWidget.articleId) {
      _resetMotion();
      _favorite = widget.favorite;
      _busy = false;
    } else if (widget.favorite != oldWidget.favorite) {
      _favorite = widget.favorite;
    }
  }

  Future<void> _toggle() async {
    final id = widget.articleId;
    if (!widget.enabled || _busy || !_pending.add(id)) return;
    final next = !_favorite;
    final save = widget.onChanged;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    String message;
    try {
      await save(next);
      if (mounted && widget.articleId == id) {
        setState(() => _favorite = next);
      }
      message = next ? 'Добавлено в избранное' : 'Убрано из избранного';
    } catch (_) {
      message = 'Не удалось изменить избранное. Повторите попытку.';
    } finally {
      _pending.remove(id);
      if (mounted && widget.articleId == id) setState(() => _busy = false);
    }
    if (messenger?.mounted == true) {
      messenger!
        ..removeCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && !_busy;
    final label = _favorite ? 'Убрать из избранного' : 'В избранное';
    final colors = Theme.of(context).colorScheme;
    Widget background(bool atStart) => ColoredBox(
          color: colors.primaryContainer,
          child: Align(
            alignment: atStart
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (atStart) ...[
                  Icon(_favorite ? Icons.bookmark_remove : Icons.bookmark_add,
                      color: colors.onPrimaryContainer),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: colors.onPrimaryContainer)),
                ),
                if (!atStart) ...[
                  const SizedBox(width: 8),
                  Icon(_favorite ? Icons.bookmark_remove : Icons.bookmark_add,
                      color: colors.onPrimaryContainer),
                ],
              ]),
            ),
          ),
        );
    return CallbackShortcuts(
      bindings: active
          ? {
              const SingleActivator(LogicalKeyboardKey.keyB, control: true):
                  _toggle
            }
          : const {},
      child: Semantics(
        customSemanticsActions:
            active ? {CustomSemanticsAction(label: label): _toggle} : const {},
        child: LayoutBuilder(builder: (context, constraints) {
          _width = constraints.maxWidth;
          return Listener(
            onPointerDown: (_) => _pointerCancelled = false,
            onPointerCancel: (_) {
              _pointerCancelled = true;
              _cancelDrag();
            },
            child: GestureDetector(
              key: ValueKey('favorite-swipe-${widget.articleId}'),
              behavior: HitTestBehavior.opaque,
              onHorizontalDragDown: active ? (_) => _interrupt() : null,
              onHorizontalDragStart: active ? (_) => _dragging = true : null,
              onHorizontalDragUpdate: active
                  ? (details) {
                      if (_pointerCancelled) return;
                      _offset.value =
                          (_offset.value + (details.primaryDelta ?? 0))
                              .clamp(-_width * .8, _width * .8);
                    }
                  : null,
              onHorizontalDragEnd: active ? _dragEnd : null,
              onHorizontalDragCancel: active ? _cancelDrag : null,
              child: AnimatedBuilder(
                animation: _offset,
                child: RepaintBoundary(
                    child: widget.builder(_favorite, _busy || !widget.enabled)),
                builder: (context, child) => ClipRect(
                  child: Stack(children: [
                    if (_offset.value != 0)
                      Positioned.fill(
                          child: ClipRect(
                        clipper: _SwipeRevealClipper(_offset.value),
                        child: Opacity(
                            opacity: (_offset.value.abs() / 80).clamp(0, 1),
                            child: background(_offset.value > 0)),
                      )),
                    Transform.translate(
                        key: ValueKey('favorite-motion-${widget.articleId}'),
                        offset: Offset(_offset.value, 0),
                        child: child),
                  ]),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _SwipeRevealClipper extends CustomClipper<Rect> {
  final double offset;
  const _SwipeRevealClipper(this.offset);
  @override
  Rect getClip(Size size) => offset > 0
      ? Rect.fromLTWH(0, 0, offset, size.height)
      : Rect.fromLTWH(size.width + offset, 0, -offset, size.height);
  @override
  bool shouldReclip(_SwipeRevealClipper oldClipper) =>
      offset != oldClipper.offset;
}
