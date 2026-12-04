import 'package:flutter/material.dart';

import '../models/enums.dart';

/// Custom component: front and back body outlines where each muscle group is shaded by how many
/// sets it received (for example in the last 7 days). Tapping a muscle reports it through
/// [onMuscleTap], so the dashboard can show "Chest – 12 sets".
///
/// Everything is drawn with Paths in a 200 × 210 design space and scaled to the widget size,
/// so it stays sharp on every screen density and needs no image assets.
class MuscleHeatMap extends StatelessWidget {
  const MuscleHeatMap({
    super.key,
    required this.setsPerMuscle,
    this.targetSets = 10,
    this.onMuscleTap,
    this.selected,
  });

  final Map<Muscle, int> setsPerMuscle;

  /// Sets per week at which a muscle is drawn in full colour (about 10 is a common weekly target).
  final int targetSets;
  final ValueChanged<Muscle>? onMuscleTap;
  final Muscle? selected;

  static const designSize = Size(200, 210);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: designSize.width / designSize.height,
      child: LayoutBuilder(builder: (context, constraints) {
        final size = constraints.biggest;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: onMuscleTap == null
              ? null
              : (details) {
                  final hit = _BodyGeometry.hitTest(details.localPosition, size);
                  if (hit != null) onMuscleTap!(hit);
                },
          child: CustomPaint(
            size: size,
            painter: _HeatMapPainter(
              sets: setsPerMuscle,
              target: targetSets,
              selected: selected,
              base: scheme.surfaceContainerHighest,
              outline: scheme.outlineVariant,
              hot: scheme.primary,
              selectedStroke: scheme.onSurface,
              label: Theme.of(context).textTheme.labelSmall!.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        );
      }),
    );
  }
}

/// Path geometry for both figures, in design-space coordinates.
class _BodyGeometry {
  static const double _backOffset = 100; // the back view is drawn 100 units to the right

  static Path _ellipse(double cx, double cy, double rx, double ry) =>
      Path()..addOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2));

  static Path _rrect(double l, double t, double r, double b, double radius) =>
      Path()..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)));

  static Path _mirror(Path Function(double cx) make, double centre, double dx) =>
      Path()..addPath(make(centre - dx), Offset.zero)..addPath(make(centre + dx), Offset.zero);

  /// Neutral silhouette for one figure centred at [cx].
  static Path silhouette(double cx) {
    final p = Path()
      ..addOval(Rect.fromCenter(center: Offset(cx, 22), width: 20, height: 24)) // head
      ..addRRect(RRect.fromLTRBR(cx - 5, 32, cx + 5, 40, const Radius.circular(2))) // neck
      ..addRRect(RRect.fromLTRBR(cx - 22, 38, cx + 22, 104, const Radius.circular(12))) // torso
      ..addRRect(RRect.fromLTRBR(cx - 20, 98, cx + 20, 116, const Radius.circular(8))); // hips
    for (final side in [-1, 1]) {
      final s = side.toDouble();
      p
        ..addRRect(RRect.fromLTRBR(cx + s * 22 - (s < 0 ? 10 : 0), 42, cx + s * 22 + (s > 0 ? 10 : 0), 96, const Radius.circular(6))) // arm
        ..addOval(Rect.fromCenter(center: Offset(cx + s * 28, 100), width: 9, height: 11)) // hand
        ..addRRect(RRect.fromLTRBR(cx + s * 11 - 9.5, 110, cx + s * 11 + 9.5, 196, const Radius.circular(8))) // leg
        ..addOval(Rect.fromCenter(center: Offset(cx + s * 11, 200), width: 14, height: 7)); // foot
    }
    return p;
  }

  /// Muscle regions in design space.
  static Map<Muscle, Path> muscles() {
    const f = 50.0; // front centre
    const b = f + _backOffset; // back centre
    return {
      // ---------- front ----------
      Muscle.chest: _mirror((x) => _rrect(x - 9, 44, x + 9, 62, 6), f, 9.5),
      Muscle.abs: _rrect(f - 9, 64, f + 9, 98, 5),
      Muscle.biceps: _mirror((x) => _ellipse(x, 60, 4.6, 10), f, 27),
      Muscle.forearms: _mirror((x) => _ellipse(x, 84, 4.2, 10), f, 27.5),
      Muscle.quads: _mirror((x) => _ellipse(x, 136, 8, 22), f, 11),
      // ---------- both views ----------
      Muscle.shoulders: Path()
        ..addPath(_mirror((x) => _ellipse(x, 45, 7, 6.5), f, 23), Offset.zero)
        ..addPath(_mirror((x) => _ellipse(x, 45, 7, 6.5), b, 23), Offset.zero),
      Muscle.calves: Path()
        ..addPath(_mirror((x) => _ellipse(x, 176, 5.5, 13), f, 11), Offset.zero)
        ..addPath(_mirror((x) => _ellipse(x, 174, 7, 14), b, 11), Offset.zero),
      // ---------- back ----------
      Muscle.back: Path()
        ..moveTo(b - 18, 42)
        ..lineTo(b + 18, 42)
        ..quadraticBezierTo(b + 21, 62, b + 13, 92)
        ..lineTo(b - 13, 92)
        ..quadraticBezierTo(b - 21, 62, b - 18, 42)
        ..close(),
      Muscle.triceps: _mirror((x) => _ellipse(x, 60, 4.6, 10), b, 27),
      Muscle.glutes: _mirror((x) => _ellipse(x, 106, 9.5, 9), b, 9.5),
      Muscle.hamstrings: _mirror((x) => _ellipse(x, 140, 7.5, 20), b, 11),
    }..update(Muscle.forearms, (front) => Path()
        ..addPath(front, Offset.zero)
        ..addPath(_mirror((x) => _ellipse(x, 84, 4.2, 10), b, 27.5), Offset.zero));
  }

  static final Map<Muscle, Path> _cache = muscles();

  static double scaleFor(Size size) =>
      (size.width / MuscleHeatMap.designSize.width).clamp(0, size.height / MuscleHeatMap.designSize.height).toDouble();

  static Muscle? hitTest(Offset local, Size size) {
    final scale = scaleFor(size);
    final point = local / scale;
    // Check small regions first so they win over the large back region.
    const order = [Muscle.forearms, Muscle.biceps, Muscle.triceps, Muscle.shoulders, Muscle.chest,
      Muscle.abs, Muscle.glutes, Muscle.calves, Muscle.hamstrings, Muscle.quads, Muscle.back];
    for (final m in order) {
      if (_cache[m]!.contains(point)) return m;
    }
    return null;
  }
}

class _HeatMapPainter extends CustomPainter {
  _HeatMapPainter({
    required this.sets,
    required this.target,
    required this.selected,
    required this.base,
    required this.outline,
    required this.hot,
    required this.selectedStroke,
    required this.label,
  });

  final Map<Muscle, int> sets;
  final int target;
  final Muscle? selected;
  final Color base;
  final Color outline;
  final Color hot;
  final Color selectedStroke;
  final TextStyle label;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = _BodyGeometry.scaleFor(size);
    canvas.save();
    canvas.scale(scale);

    final bodyFill = Paint()..color = base;
    final bodyStroke = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (final cx in [50.0, 150.0]) {
      final s = _BodyGeometry.silhouette(cx);
      canvas.drawPath(s, bodyFill);
      canvas.drawPath(s, bodyStroke);
    }

    _BodyGeometry._cache.forEach((muscle, path) {
      final count = sets[muscle] ?? 0;
      final t = (count / target).clamp(0.0, 1.0);
      final fill = count == 0 ? base.withValues(alpha: 0) : Color.lerp(hot.withValues(alpha: 0.25), hot, t)!;
      canvas.drawPath(path, Paint()..color = fill);
      canvas.drawPath(path, Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6);
      if (muscle == selected) {
        canvas.drawPath(path, Paint()
          ..color = selectedStroke
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
      }
    });

    for (final (text, x) in [('FRONT', 50.0), ('BACK', 150.0)]) {
      final tp = TextPainter(text: TextSpan(text: text, style: label.copyWith(fontSize: 8, letterSpacing: 1.5)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, 204 - tp.height / 2));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeatMapPainter old) =>
      old.sets != sets || old.selected != selected || old.hot != hot || old.base != base || old.target != target;
}
