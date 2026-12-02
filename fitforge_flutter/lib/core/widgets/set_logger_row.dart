import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/enums.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Custom component: one row in the live workout for logging a set.
///
///  [ 1 ]  last: 60×10   [ 62.5 ] kg × [ 10 ]   (✓)
///
/// Weight is typed in the user's unit and reported back in kilograms. The check button marks
/// the set as done, which also starts the rest timer in the parent screen. Invalid input is
/// shown with a red outline instead of being accepted silently.
class SetLoggerRow extends StatefulWidget {
  const SetLoggerRow({
    super.key,
    required this.setNumber,
    required this.weightKg,
    required this.reps,
    required this.completed,
    required this.unit,
    required this.onChanged,
    required this.onToggleComplete,
    this.previous,
    this.targetReps,
  });

  final int setNumber;
  final double weightKg;
  final int reps;
  final bool completed;
  final WeightUnit unit;
  final String? previous;
  final String? targetReps;
  final void Function(double weightKg, int reps) onChanged;
  final VoidCallback onToggleComplete;

  @override
  State<SetLoggerRow> createState() => _SetLoggerRowState();
}

class _SetLoggerRowState extends State<SetLoggerRow> {
  late final TextEditingController _weight;
  late final TextEditingController _reps;
  bool _weightError = false;
  bool _repsError = false;

  @override
  void initState() {
    super.initState();
    _weight = TextEditingController(text: _weightText(widget.weightKg));
    _reps = TextEditingController(text: widget.reps == 0 ? '' : '${widget.reps}');
  }

  String _weightText(double kg) => kg == 0 ? '' : Fmt.weight(kg, widget.unit, withUnit: false);

  @override
  void didUpdateWidget(covariant SetLoggerRow old) {
    super.didUpdateWidget(old);
    // Only overwrite the text if the value really changed from outside (not while the user types).
    final typedKg = widget.unit.toKg(double.tryParse(_weight.text.replaceAll(',', '.')) ?? 0);
    if ((typedKg - widget.weightKg).abs() > 0.05 || old.unit != widget.unit) _weight.text = _weightText(widget.weightKg);
    if ((int.tryParse(_reps.text) ?? 0) != widget.reps) _reps.text = widget.reps == 0 ? '' : '${widget.reps}';
  }

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    super.dispose();
  }

  void _emit() {
    final w = _weight.text.trim().isEmpty ? 0.0 : double.tryParse(_weight.text.replaceAll(',', '.'));
    final r = _reps.text.trim().isEmpty ? 0 : int.tryParse(_reps.text);
    final weightKg = w == null ? null : widget.unit.toKg(w);
    setState(() {
      _weightError = weightKg == null || weightKg < 0 || weightKg > 1000;
      _repsError = r == null || r < 0 || r > 200;
    });
    if (!_weightError && !_repsError) widget.onChanged(weightKg!, r!);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final done = widget.completed;
    final canComplete = widget.reps > 0 && !_weightError && !_repsError;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: done ? AppTheme.success.withValues(alpha: 0.12) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: done ? AppTheme.success : scheme.surfaceContainerHighest,
            child: Text('${widget.setNumber}',
                style: text.labelLarge?.copyWith(color: done ? Colors.white : scheme.onSurface, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.previous ?? (widget.targetReps != null ? 'target ${widget.targetReps}' : '—'),
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _NumberBox(
            key: Key('weight-${widget.setNumber}'),
            controller: _weight,
            hint: widget.unit.label,
            width: 70,
            error: _weightError,
            decimal: true,
            enabled: !done,
            onChanged: (_) => _emit(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text('×', style: text.titleMedium?.copyWith(color: scheme.onSurfaceVariant)),
          ),
          _NumberBox(
            key: Key('reps-${widget.setNumber}'),
            controller: _reps,
            hint: 'reps',
            width: 56,
            error: _repsError,
            enabled: !done,
            onChanged: (_) => _emit(),
          ),
          const SizedBox(width: 4),
          IconButton(
            key: Key('complete-${widget.setNumber}'),
            tooltip: done ? 'Mark as not done' : 'Mark set as done',
            onPressed: done || canComplete
                ? () {
                    HapticFeedback.lightImpact();
                    widget.onToggleComplete();
                  }
                : null,
            icon: Icon(done ? Icons.check_circle : Icons.check_circle_outline),
            color: done ? AppTheme.success : scheme.primary,
            iconSize: 30,
          ),
        ],
      ),
    );
  }
}

class _NumberBox extends StatelessWidget {
  const _NumberBox({
    super.key,
    required this.controller,
    required this.hint,
    required this.width,
    required this.error,
    required this.onChanged,
    this.decimal = false,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String hint;
  final double width;
  final bool error;
  final bool decimal;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
        enabled: enabled,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.,]' : r'[0-9]')), LengthLimitingTextInputFormatter(6)],
        style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]),
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          enabledBorder: error
              ? OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: scheme.error, width: 1.5))
              : OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: error ? scheme.error : scheme.primary, width: 1.5)),
        ),
        onChanged: onChanged,
      ),
    );
  }
}
