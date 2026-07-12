import 'package:flutter/material.dart';

import '../models/workout_plan.dart';
import '../theme/app_spacing.dart';

/// The set-by-set breakdown of a [WorkoutPlan]: a numbered row per set, the
/// max-effort set badged, and a total.
///
/// One widget for what home, settings and onboarding each used to draw their
/// own way. The max set is taken from [WorkoutPlan.maxSetIndex] rather than by
/// finding the largest number, so a plan whose sets tie on rep count still
/// badges exactly one. Colors come from the ambient [ColorScheme]; nothing here
/// is hardcoded, so the preview tracks the theme.
class WorkoutPreview extends StatelessWidget {
  const WorkoutPreview({super.key, required this.plan, this.title});

  final WorkoutPlan plan;

  /// Heading shown above the sets. Omitted when null.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          Text(
            title!,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        for (var i = 0; i < plan.setCount; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
            child: _SetRow(
              setNumber: i + 1,
              reps: plan.reps[i],
              isMax: plan.isMaxSet(i),
              colorScheme: colorScheme,
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        const Divider(),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Total',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 14,
              ),
            ),
            Text(
              '${plan.totalReps} push-ups',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ],
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.setNumber,
    required this.reps,
    required this.isMax,
    required this.colorScheme,
  });

  final int setNumber;
  final int reps;
  final bool isMax;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final accent = isMax ? colorScheme.secondary : colorScheme.primary;

    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(
            '$setNumber',
            style: TextStyle(
              color: colorScheme.onPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text('$reps push-ups', style: const TextStyle(fontSize: 16)),
        if (isMax) ...[
          const SizedBox(width: AppSpacing.xs),
          _MaxBadge(color: colorScheme.secondary),
        ],
      ],
    );
  }
}

class _MaxBadge extends StatelessWidget {
  const _MaxBadge({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'MAX',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
