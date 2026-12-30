import 'package:flutter/material.dart';

import 'glass_panel.dart';

/// Keeps categories visible while the search bubble collapses out of the list.
class CollapsingLibraryPanel extends SliverPersistentHeaderDelegate {
  final Widget search;
  final Widget? categories;
  final double categoryHeight;

  const CollapsingLibraryPanel({
    required this.search,
    required this.categories,
    required this.categoryHeight,
  });

  double get _categoryExtent => categories == null ? 0 : categoryHeight;

  @override
  double get maxExtent => 76 + _categoryExtent;

  @override
  double get minExtent => categories == null ? 0 : 12 + _categoryExtent;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final fraction = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final searchOpacity = (1 - fraction * 2).clamp(0.0, 1.0);
    final spacing = categories == null ? 1 - fraction : 1.0;
    return ClipRect(
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 4 * spacing, 12, 8 * spacing),
        child: GlassPanel(
          radius: 24 - 8 * fraction,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: 8,
                right: 8,
                top: -64 * fraction,
                child: IgnorePointer(
                  ignoring: searchOpacity == 0,
                  child: ExcludeSemantics(
                    excluding: searchOpacity == 0,
                    child: Opacity(opacity: searchOpacity, child: search),
                  ),
                ),
              ),
              if (categories != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: categoryHeight,
                  child: categories!,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant CollapsingLibraryPanel oldDelegate) =>
      search != oldDelegate.search ||
      categories != oldDelegate.categories ||
      categoryHeight != oldDelegate.categoryHeight;
}
