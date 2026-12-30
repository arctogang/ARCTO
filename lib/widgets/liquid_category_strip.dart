import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'glass_panel.dart';

class LiquidCategoryItem {
  final String id, label;
  final String? iconAsset;
  final bool selected;
  final VoidCallback onTap;
  const LiquidCategoryItem(
      {required this.id,
      required this.label,
      required this.selected,
      required this.onTap,
      this.iconAsset});
}

/// Variable-width filters retain multiple selection while one lens follows focus.
class LiquidCategoryStrip extends StatefulWidget {
  final List<LiquidCategoryItem> items;
  const LiquidCategoryStrip({super.key, required this.items});
  @override
  State<LiquidCategoryStrip> createState() => _LiquidCategoryStripState();
}

class _LiquidCategoryStripState extends State<LiquidCategoryStrip>
    with SingleTickerProviderStateMixin {
  final _contentKey = GlobalKey();
  final _keys = <String, GlobalKey>{};
  late final _travel = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 620));
  Rect? _from, _to;
  String? _focusId;
  bool _queued = false;
  bool _visible = false;
  double _contentWidth = 0;
  Rect? get _current => _to == null
      ? null
      : Rect.lerp(
          _from ?? _to, _to, Curves.easeOutBack.transform(_travel.value));

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(covariant LiquidCategoryStrip old) {
    super.didUpdateWidget(old);
    _schedule();
  }

  void _schedule() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!mounted) return;
      final selected = widget.items.where((item) => item.selected).toList();
      if (selected.isEmpty) {
        if (_visible) setState(() => _visible = false);
        return;
      }
      final focused = selected.where((item) => item.id == _focusId);
      final id = focused.isEmpty ? selected.last.id : focused.first.id;
      final content = _contentKey.currentContext?.findRenderObject();
      final chip = _keys[id]?.currentContext?.findRenderObject();
      if (content is! RenderBox ||
          chip is! RenderBox ||
          !content.hasSize ||
          !chip.hasSize) {
        return;
      }
      _contentWidth = content.size.width;
      final rect =
          chip.localToGlobal(Offset.zero, ancestor: content) & chip.size;
      if (_visible && rect == _to) return;
      final previous = _current;
      final reduce = MediaQuery.of(context).disableAnimations;
      setState(() {
        _focusId = id;
        _from = previous ?? rect;
        _to = rect;
        _visible = true;
      });
      if (previous == null || reduce) {
        _travel.value = 1;
      } else {
        _travel.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduced = MediaQuery.of(context).disableAnimations;
    final height =
        math.max(52.0, MediaQuery.textScalerOf(context).scale(14) * 1.4 + 24);
    return SizedBox(
        height: height,
        child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Stack(key: _contentKey, children: [
              AnimatedBuilder(
                  animation: _travel,
                  builder: (context, _) {
                    final rect = _current;
                    if (rect == null) return const SizedBox.shrink();
                    final stretch =
                        reduced ? 0.0 : math.sin(_travel.value * math.pi) * .12;
                    final width = math.min(
                        _contentWidth, rect.width + rect.height * stretch);
                    final left = (rect.center.dx - width / 2)
                        .clamp(0.0, math.max(0.0, _contentWidth - width))
                        .toDouble();
                    return Positioned(
                        left: left,
                        top: rect.top + rect.height * stretch * .16,
                        width: width,
                        height: rect.height * (1 - stretch * .32),
                        child: IgnorePointer(
                            child: AnimatedOpacity(
                                opacity: _visible ? 1 : 0,
                                duration: reduced
                                    ? Duration.zero
                                    : const Duration(milliseconds: 180),
                                child: GlassPanel(
                                    key: const ValueKey('liquid-category-lens'),
                                    radius: 24,
                                    blur: false,
                                    child: DecoratedBox(
                                        decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(24),
                                            color: colors.primary
                                                .withValues(alpha: .12)))))));
                  }),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (final item in widget.items)
                      Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Semantics(
                              button: true,
                              selected: item.selected,
                              child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(24),
                                    onTap: () {
                                      _focusId = item.id;
                                      item.onTap();
                                      _schedule();
                                    },
                                    child: Container(
                                        key: _keys.putIfAbsent(
                                            item.id, GlobalKey.new),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(24),
                                            color: item.selected
                                                ? colors.primary
                                                    .withValues(alpha: .08)
                                                : colors.surface
                                                    .withValues(alpha: .22)),
                                        child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (item.iconAsset != null) ...[
                                                ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            9),
                                                    child: Image.asset(
                                                        item.iconAsset!,
                                                        width: 22,
                                                        height: 22,
                                                        fit: BoxFit.cover,
                                                        cacheWidth: 88)),
                                                const SizedBox(width: 8)
                                              ],
                                              Text(item.label,
                                                  style: TextStyle(
                                                      fontSize: 14,
                                                      fontWeight: item.selected
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                      color: colors.onSurface)),
                                            ])),
                                  )))),
                  ])),
            ])));
  }
}
