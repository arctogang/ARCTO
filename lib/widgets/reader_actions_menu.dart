import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../theme/arcto_motion.dart';

enum ReaderAction { smallerText, largerText, favorite, copy, listen, start }

class ReaderActionItem {
  final ReaderAction action;
  final IconData icon;
  final String label;
  final bool enabled;
  const ReaderActionItem(this.action, this.icon, this.label,
      {this.enabled = true});
}

/// Toolbar menu. Only one control is painted at the anchor, even mid-transition.
class ReaderActionsMenuButton extends StatefulWidget {
  final List<ReaderActionItem> Function() items;
  final Future<void> Function(ReaderAction) onSelected;
  final Listenable? updates;
  const ReaderActionsMenuButton(
      {super.key, required this.items, required this.onSelected, this.updates});

  @override
  State<ReaderActionsMenuButton> createState() =>
      _ReaderActionsMenuButtonState();
}

class _ReaderActionsMenuButtonState extends State<ReaderActionsMenuButton> {
  final _anchor = GlobalKey();
  final _focus = FocusNode();
  bool _busy = false;
  bool _isOpen = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_busy) return;
    final navigator = Navigator.of(context);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final box = _anchor.currentContext!.findRenderObject()! as RenderBox;
    final anchor = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    final padding = MediaQuery.paddingOf(navigator.overlay!.context);
    final route = _ReaderActionsRoute(
        rightMargin: overlay.size.width - anchor.right - padding.right,
        topMargin: anchor.top - padding.top,
        foreground: IconTheme.of(context).color ??
            Theme.of(context).colorScheme.onPrimary,
        themes: InheritedTheme.capture(from: context, to: navigator.context),
        items: widget.items,
        updates: widget.updates,
        reducedMotion: MediaQuery.disableAnimationsOf(context),
        dismissLabel:
            MaterialLocalizations.of(context).modalBarrierDismissLabel);
    setState(() {
      _busy = true;
      _isOpen = true;
    });
    try {
      final action = await navigator.push(route);
      // Do not run an action behind an invisible, still-closing modal surface.
      await route.completed;
      if (!mounted) return;
      setState(() => _isOpen = false);
      _focus.requestFocus();
      if (action != null) await widget.onSelected(action);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Не удалось выполнить действие. Попробуйте ещё раз.')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _isOpen = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        key: _anchor,
        width: 48,
        height: 48,
        child: IgnorePointer(
            ignoring: _isOpen,
            child: Opacity(
                opacity: _isOpen ? 0 : 1,
                child: IconButton(
                  focusNode: _focus,
                  tooltip: 'Действия в читалке',
                  onPressed: _open,
                  icon: const Icon(Icons.more_vert),
                ))),
      );
}

class _ReaderActionsRoute extends PopupRoute<ReaderAction> {
  final double rightMargin;
  final double topMargin;
  final Color foreground;
  final CapturedThemes themes;
  final List<ReaderActionItem> Function() items;
  final Listenable? updates;
  final bool reducedMotion;
  final String dismissLabel;
  CurvedAnimation? _curve;
  bool _closing = false;
  _ReaderActionsRoute(
      {required this.rightMargin,
      required this.topMargin,
      required this.foreground,
      required this.themes,
      required this.items,
      required this.updates,
      required this.reducedMotion,
      required this.dismissLabel});

  @override
  Duration get transitionDuration =>
      reducedMotion ? Duration.zero : ArctoMotion.enter;
  @override
  Duration get reverseTransitionDuration =>
      reducedMotion ? Duration.zero : ArctoMotion.exit;
  @override
  Color get barrierColor => Colors.black.withValues(alpha: .16);
  @override
  bool get barrierDismissible => true;
  @override
  String get barrierLabel => dismissLabel;

  void _close([ReaderAction? action]) {
    if (_closing) return;
    navigator?.pop(action);
  }

  @override
  bool didPop(ReaderAction? result) {
    _closing = true;
    return super.didPop(result);
  }

  @override
  void dispose() {
    _curve?.dispose();
    super.dispose();
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation) {
    return themes.wrap(LayoutBuilder(builder: (context, constraints) {
      final media = MediaQuery.of(context);
      final right = media.padding.right + math.max(0.0, rightMargin);
      final anchor = Rect.fromLTWH(constraints.maxWidth - right - 48,
          media.padding.top + math.max(0.0, topMargin), 48, 48);
      final panelRight = math.max(right, media.padding.right + 8);
      final width = math.min(
          320.0, constraints.maxWidth - panelRight - media.padding.left - 8);
      final top = anchor.bottom + 6;
      final height = math.max(
          48.0,
          constraints.maxHeight -
              top -
              math.max(media.padding.bottom, media.viewInsets.bottom) -
              8);
      final curve = _curve ??= CurvedAnimation(
          parent: animation,
          curve: ArctoMotion.settleCurve,
          reverseCurve: ArctoMotion.exitCurve);
      Widget panel() => Material(
            key: const ValueKey('reader-actions-panel'),
            color: Theme.of(context).colorScheme.surface,
            elevation: 8,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final item in items())
                  ListTile(
                    key: ValueKey('reader-action-${item.action.name}'),
                    enabled: item.enabled,
                    leading: Icon(item.icon),
                    title: Text(item.label),
                    onTap: item.enabled ? () => _close(item.action) : null,
                  ),
              ]),
            ),
          );
      return Stack(children: [
        Positioned(
          right: panelRight,
          top: top,
          width: width,
          child: FadeTransition(
            opacity: curve,
            child: ScaleTransition(
              scale: Tween<double>(begin: .88, end: 1).animate(curve),
              alignment: Alignment.topRight,
              child: SlideTransition(
                position: Tween<Offset>(
                        begin: const Offset(0, -.035), end: Offset.zero)
                    .animate(curve),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: height),
                  child: updates == null
                      ? panel()
                      : ListenableBuilder(
                          listenable: updates!, builder: (_, __) => panel()),
                ),
              ),
            ),
          ),
        ),
        Positioned.fromRect(
          rect: anchor,
          child: Material(
              type: MaterialType.transparency,
              child: IconButton(
                color: foreground,
                autofocus: true,
                tooltip: 'Закрыть меню действий',
                onPressed: _close,
                icon: const Icon(Icons.close),
              )),
        ),
      ]);
    }));
  }
}
