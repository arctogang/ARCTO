import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'glass_panel.dart';

class LiquidNavigationBar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  const LiquidNavigationBar(
      {super.key, required this.selectedIndex, required this.onSelected});
  @override
  State<LiquidNavigationBar> createState() => _LiquidNavigationBarState();
}

class _LiquidNavigationBarState extends State<LiquidNavigationBar>
    with SingleTickerProviderStateMixin {
  static const _icons = [
    Icons.menu_book,
    Icons.people_outline,
    Icons.bookmark_outline,
    Icons.swap_horiz
  ];
  static const _labels = ['Библиотека', 'Авторы', 'Избранное', 'Сайты'];
  late final _travel = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 620));
  late double _from = widget.selectedIndex.toDouble();
  late double _to = _from;
  double get _position =>
      _from + (_to - _from) * Curves.easeOutBack.transform(_travel.value);
  @override
  void didUpdateWidget(covariant LiquidNavigationBar old) {
    super.didUpdateWidget(old);
    if (old.selectedIndex != widget.selectedIndex) {
      _from = _position;
      _to = widget.selectedIndex.toDouble();
      if (MediaQuery.of(context).disableAnimations) {
        _from = _to;
        _travel.value = 1;
      } else {
        _travel.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
        top: false,
        child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: GlassPanel(
                radius: 34,
                child: SizedBox(
                    height: 74,
                    child: LayoutBuilder(builder: (context, box) {
                      final cell = box.maxWidth / 4;
                      return GestureDetector(
                        onHorizontalDragUpdate: (details) {
                          final index = (details.localPosition.dx / cell)
                              .floor()
                              .clamp(0, 3);
                          if (index != widget.selectedIndex) {
                            widget.onSelected(index);
                          }
                        },
                        child: Stack(children: [
                          AnimatedBuilder(
                              animation: _travel,
                              builder: (context, _) {
                                final stretch =
                                    math.sin(_travel.value * math.pi) *
                                        (_to - _from).abs().clamp(0, 1);
                                final width = cell - 10 + stretch * cell * .18;
                                final center =
                                    _position.clamp(0, 3) * cell + cell / 2;
                                return Positioned(
                                    left: (center - width / 2)
                                        .clamp(5.0, box.maxWidth - width - 5),
                                    top: 6,
                                    width: width,
                                    height: 62,
                                    child: Transform.scale(
                                        key: const ValueKey(
                                            'liquid-navigation-lens'),
                                        scaleX: 1,
                                        scaleY: 1 - stretch * .12,
                                        child: GlassPanel(
                                            radius: 29,
                                            blur: false,
                                            child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            29),
                                                    color: colors.primary
                                                        .withValues(
                                                            alpha: .12))))));
                              }),
                          Row(
                              children: List.generate(
                                  4,
                                  (i) => Expanded(
                                      child: Semantics(
                                          selected: i == widget.selectedIndex,
                                          button: true,
                                          label: _labels[i],
                                          child: InkWell(
                                            borderRadius:
                                                BorderRadius.circular(30),
                                            onTap: () => widget.onSelected(i),
                                            child: SizedBox(
                                                height: 74,
                                                child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      AnimatedScale(
                                                          scale: i ==
                                                                  widget
                                                                      .selectedIndex
                                                              ? 1.1
                                                              : 1,
                                                          duration:
                                                              const Duration(
                                                                  milliseconds:
                                                                      320),
                                                          curve: Curves
                                                              .easeOutBack,
                                                          child: Icon(_icons[i],
                                                              size: 23,
                                                              color: i ==
                                                                      widget
                                                                          .selectedIndex
                                                                  ? colors
                                                                      .primary
                                                                  : colors
                                                                      .onSurface
                                                                      .withValues(
                                                                          alpha:
                                                                              .65))),
                                                      const SizedBox(height: 5),
                                                      Text(_labels[i],
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                              fontSize: 10,
                                                              fontWeight: i ==
                                                                      widget
                                                                          .selectedIndex
                                                                  ? FontWeight
                                                                      .w700
                                                                  : FontWeight
                                                                      .w500,
                                                              color: colors
                                                                  .onSurface)),
                                                    ])),
                                          ))))),
                        ]),
                      );
                    })))));
  }
}
