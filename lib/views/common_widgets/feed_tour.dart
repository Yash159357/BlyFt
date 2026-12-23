import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A gesture the tour acts out when a step has nothing on screen to point at.
enum TourGesture { none, swipeUp, swipeRight }

/// One step of the first-run tour of the feed.
class FeedTourStep {
  const FeedTourStep({
    required this.icon,
    required this.title,
    required this.body,
    this.target,
    this.gesture = TourGesture.none,
  });

  /// What to spotlight. A step whose target isn't on screen is left out.
  final GlobalKey? target;
  final IconData icon;
  final String title;
  final String body;
  final TourGesture gesture;
}

/// Labels for the tour's buttons, passed in so this widget stays free of
/// the app's localisation setup.
class FeedTourLabels {
  const FeedTourLabels({
    required this.next,
    required this.skip,
    required this.done,
  });

  final String next;
  final String skip;
  final String done;
}

/// Shows the tour over the current screen. Completes when the reader
/// finishes it, skips it or presses back.
Future<void> showFeedTour(
  BuildContext context, {
  required List<FeedTourStep> steps,
  required FeedTourLabels labels,
}) async {
  final screen = MediaQuery.sizeOf(context);
  final resolved = <_ResolvedStep>[];
  for (final step in steps) {
    if (step.target == null) {
      resolved.add(_ResolvedStep(step, null));
      continue;
    }
    final rect = _rectOf(step.target!, screen);
    if (rect != null) resolved.add(_ResolvedStep(step, rect));
  }
  if (resolved.isEmpty) return;

  await Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder:
          (context, animation, _) => _FeedTour(steps: resolved, labels: labels),
      transitionsBuilder:
          (context, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// The on-screen rectangle of [key], or null when it isn't laid out or
/// isn't fully visible (for example a card that was scrolled away).
Rect? _rectOf(GlobalKey key, Size screen) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  if (box.size.isEmpty) return null;
  final rect = box.localToGlobal(Offset.zero) & box.size;
  final visible = (Offset.zero & screen).inflate(1);
  if (!visible.contains(rect.topLeft) || !visible.contains(rect.bottomRight)) {
    return null;
  }
  return rect;
}

class _ResolvedStep {
  const _ResolvedStep(this.step, this.hole);

  final FeedTourStep step;

  /// The spotlight, already padded; null for gesture-only steps.
  final Rect? hole;
}

class _FeedTour extends StatefulWidget {
  const _FeedTour({required this.steps, required this.labels});

  final List<_ResolvedStep> steps;
  final FeedTourLabels labels;

  @override
  State<_FeedTour> createState() => _FeedTourState();
}

class _FeedTourState extends State<_FeedTour>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop;
  int _index = 0;

  bool get _isLast => _index == widget.steps.length - 1;

  @override
  void initState() {
    super.initState();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect "remove animations" in the system accessibility settings.
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop.stop();
      _loop.value = 0.5;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_isLast) {
      Navigator.of(context).pop();
    } else {
      setState(() => _index++);
    }
  }

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final current = widget.steps[_index];
    final hole = current.hole?.inflate(8);
    final brand = brandOf(context);
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Dimmed screen with a hole over the current target. Tapping
          // anywhere moves on, so the feed underneath can't be used by mistake.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: TweenAnimationBuilder<Rect?>(
                // No target: shrink the spotlight to nothing mid-screen.
                tween: RectTween(
                  end:
                      hole ??
                      Rect.fromCenter(
                        center: size.center(Offset.zero),
                        width: 0,
                        height: 0,
                      ),
                ),
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
                builder:
                    (context, rect, _) => AnimatedBuilder(
                      animation: _loop,
                      builder:
                          (context, _) => CustomPaint(
                            painter: _ScrimPainter(
                              hole: rect,
                              ring: brand,
                              pulse: _loop.value,
                            ),
                          ),
                    ),
              ),
            ),
          ),
          if (current.step.gesture != TourGesture.none)
            Positioned(
              left: 0,
              right: 0,
              top: size.height * 0.22,
              child: IgnorePointer(
                child: Center(
                  child: _SwipeHint(
                    key: ValueKey(current.step.gesture),
                    gesture: current.step.gesture,
                    animation: _loop,
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder:
                  (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.03),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
              child: Stack(
                key: ValueKey(_index),
                children: [
                  _positionCard(
                    hole: hole,
                    size: size,
                    pad: pad,
                    child: _TourCard(
                      step: current.step,
                      index: _index,
                      count: widget.steps.length,
                      labels: widget.labels,
                      isLast: _isLast,
                      onNext: _next,
                      onSkip: _close,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Puts the card next to the spotlight: below it when the target is in
  /// the top half of the screen, above it otherwise. Gesture steps sit low.
  Widget _positionCard({
    required Rect? hole,
    required Size size,
    required EdgeInsets pad,
    required Widget child,
  }) {
    const side = 20.0;
    const gap = 16.0;
    if (hole == null) {
      return Positioned(
        left: side,
        right: side,
        bottom: pad.bottom + 32,
        child: child,
      );
    }
    if (hole.center.dy < size.height / 2) {
      return Positioned(
        left: side,
        right: side,
        top: hole.bottom + gap,
        child: child,
      );
    }
    return Positioned(
      left: side,
      right: side,
      bottom: size.height - hole.top + gap,
      child: child,
    );
  }
}

class _TourCard extends StatelessWidget {
  const _TourCard({
    required this.step,
    required this.index,
    required this.count,
    required this.labels,
    required this.isLast,
    required this.onNext,
    required this.onSkip,
  });

  final FeedTourStep step;
  final int index;
  final int count;
  final FeedTourLabels labels;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final brand = brandOf(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(
        color: p.panelTop,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.fieldBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: brand.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(step.icon, color: brand, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  step.title,
                  style: TextStyle(
                    color: p.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            step.body,
            style: TextStyle(color: p.mutedText, fontSize: 14.5, height: 1.45),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _Dots(index: index, count: count, active: brand, idle: p.track),
              const Spacer(),
              if (!isLast)
                TextButton(
                  onPressed: onSkip,
                  style: TextButton.styleFrom(
                    foregroundColor: p.mutedText,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    minimumSize: const Size(0, 42),
                  ),
                  child: Text(labels.skip),
                ),
              const SizedBox(width: 4),
              FilledButton(
                onPressed: onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: brand,
                  foregroundColor: onBrand,
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(isLast ? labels.done : labels.next),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Progress: the current step is a short bar, the rest are dots.
class _Dots extends StatelessWidget {
  const _Dots({
    required this.index,
    required this.count,
    required this.active,
    required this.idle,
  });

  final int index;
  final int count;
  final Color active;
  final Color idle;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            margin: const EdgeInsets.only(right: 6),
            width: i == index ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == index ? active : idle,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}

/// A finger moving along a track, acting out the swipe.
class _SwipeHint extends StatelessWidget {
  const _SwipeHint({super.key, required this.gesture, required this.animation});

  final TourGesture gesture;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final vertical = gesture == TourGesture.swipeUp;
    const long = 168.0;
    const short = 60.0;
    const dot = 40.0;
    final travel = long - dot - 16;

    return SizedBox(
      width: vertical ? short : long,
      height: vertical ? long : short,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          // Move for the first 70% of the loop, then fade and start over.
          final t = Curves.easeInOutCubic.transform(
            (animation.value / 0.7).clamp(0.0, 1.0),
          );
          final fade =
              animation.value < 0.7
                  ? 1.0
                  : 1 - ((animation.value - 0.7) / 0.3).clamp(0.0, 1.0);
          final along = 8 + travel * t;
          return Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(short / 2),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                  ),
                ),
              ),
              Align(
                alignment:
                    vertical ? Alignment.topCenter : Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    vertical
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_right_rounded,
                    color: Colors.white.withValues(alpha: 0.5),
                    size: 22,
                  ),
                ),
              ),
              Positioned(
                left: vertical ? (short - dot) / 2 : along,
                bottom: vertical ? along : (short - dot) / 2,
                child: Opacity(
                  opacity: fade,
                  child: Container(
                    width: dot,
                    height: dot,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.9),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.35),
                          blurRadius: 18,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ScrimPainter extends CustomPainter {
  _ScrimPainter({required this.hole, required this.ring, required this.pulse});

  final Rect? hole;
  final Color ring;
  final double pulse;

  static const _radius = Radius.circular(16);

  @override
  void paint(Canvas canvas, Size size) {
    final scrim = Paint()..color = Colors.black.withValues(alpha: 0.78);
    final screen = Path()..addRect(Offset.zero & size);
    if (hole == null || hole!.isEmpty) {
      canvas.drawPath(screen, scrim);
      return;
    }
    final spot = RRect.fromRectAndRadius(hole!, _radius);
    canvas.drawPath(
      Path.combine(PathOperation.difference, screen, Path()..addRRect(spot)),
      scrim,
    );
    // Steady outline plus a soft ring that grows and fades.
    canvas.drawRRect(
      spot,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ring,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(hole!.inflate(10 * pulse), _radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ring.withValues(alpha: 0.5 * (1 - pulse)),
    );
  }

  @override
  bool shouldRepaint(_ScrimPainter old) =>
      old.hole != hole || old.ring != ring || old.pulse != pulse;
}
