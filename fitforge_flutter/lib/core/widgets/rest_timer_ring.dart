import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/formatters.dart';

/// Custom component: an animated circular countdown for the rest between sets.
///
/// Drawn with a [CustomPainter] rather than CircularProgressIndicator so it can show a rounded
/// sweep, a glowing end cap and the remaining time inside the ring. The user can add 15 s or skip.
/// When the time runs out the phone vibrates and [onFinished] is called.
class RestTimerRing extends StatefulWidget {
  const RestTimerRing({
    super.key,
    required this.duration,
    required this.onFinished,
    this.size = 200,
    this.label = 'Rest',
  });

  final Duration duration;
  final VoidCallback onFinished;
  final double size;
  final String label;

  @override
  State<RestTimerRing> createState() => RestTimerRingState();
}

class RestTimerRingState extends State<RestTimerRing> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Duration _total;

  Duration get remaining => _total * (1 - _controller.value);

  @override
  void initState() {
    super.initState();
    _total = widget.duration;
    _controller = AnimationController(vsync: this, duration: _total)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          HapticFeedback.heavyImpact();
          widget.onFinished();
        }
      })
      ..forward();
  }

  /// Adds time without restarting the ring: the elapsed part stays elapsed.
  void addTime(Duration extra) {
    final elapsed = _total * _controller.value;
    setState(() {
      _total += extra;
      _controller.duration = _total;
      _controller.forward(from: elapsed.inMilliseconds / _total.inMilliseconds);
    });
  }

  void skip() {
    _controller.stop();
    widget.onFinished();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final left = remaining;
            return Semantics(
              label: '${widget.label} timer, ${left.inSeconds} seconds left',
              child: SizedBox.square(
                dimension: widget.size,
                child: CustomPaint(
                  painter: _RingPainter(
                    progress: 1 - _controller.value,
                    track: scheme.surfaceContainerHighest,
                    color: left.inSeconds <= 5 ? scheme.error : scheme.primary,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(widget.label.toUpperCase(),
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(letterSpacing: 2, color: scheme.onSurfaceVariant)),
                        Text(
                          Fmt.clock(Duration(seconds: (left.inMilliseconds / 1000).ceil())),
                          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedButton.icon(
              key: const Key('rest-add-15'),
              onPressed: () => addTime(const Duration(seconds: 15)),
              icon: const Icon(Icons.add),
              label: const Text('15 s'),
            ),
            const SizedBox(width: 12),
            FilledButton.tonalIcon(
              key: const Key('rest-skip'),
              onPressed: skip,
              icon: const Icon(Icons.skip_next),
              label: const Text('Skip'),
            ),
          ],
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.track, required this.color});

  final double progress;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(center, radius, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track);

    if (progress <= 0) return;
    final sweep = 2 * math.pi * progress;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 3 * math.pi / 2,
        colors: [color.withValues(alpha: 0.55), color],
        stops: [0, progress.clamp(0.01, 1.0)],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, arc);

    // Glowing dot at the moving end of the arc.
    final angle = -math.pi / 2 + sweep;
    final end = center + Offset(math.cos(angle), math.sin(angle)) * radius;
    canvas.drawCircle(end, stroke * 0.9, Paint()
      ..color = color.withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawCircle(end, stroke / 2.6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color || old.track != track;
}
