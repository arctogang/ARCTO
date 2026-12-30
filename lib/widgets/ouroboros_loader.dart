import 'package:flutter/material.dart';

/// Вращающийся уроборос — используется как индикатор загрузки везде
/// в приложении вместо стандартного CircularProgressIndicator.
class OuroborosLoader extends StatefulWidget {
  final double size;

  const OuroborosLoader({super.key, this.size = 64});

  @override
  State<OuroborosLoader> createState() => _OuroborosLoaderState();
}

class _OuroborosLoaderState extends State<OuroborosLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: Image.asset(
        'assets/images/ouroboros.webp',
        width: widget.size,
        height: widget.size,
        color: Theme.of(context).colorScheme.primary,
        colorBlendMode: BlendMode.srcIn,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}