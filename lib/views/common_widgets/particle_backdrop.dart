import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/common_appbar.dart'
    show ParticlesPainter;
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:flutter/material.dart';

/// Drifting particles behind a screen header. Tinted with the brand colour
/// and faded out downwards so there is no hard edge. Place it first in a
/// [Stack]; it ignores touches.
class ParticleBackdrop extends StatefulWidget {
  const ParticleBackdrop({super.key, this.height = 300});

  final double height;

  @override
  State<ParticleBackdrop> createState() => _ParticleBackdropState();
}

class _ParticleBackdropState extends State<ParticleBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final brand = brandOf(context);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: widget.height,
      child: IgnorePointer(
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback:
              (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.transparent],
                stops: [0.25, 1.0],
              ).createShader(rect),
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      brand.withAlpha(p.isDark ? 70 : 28),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _controller,
                builder:
                    (_, __) => CustomPaint(
                      painter: ParticlesPainter(brand, _controller.value),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
