import 'package:flutter/material.dart';

/// A bounded integer stepper that presents itself as an outlined form field.
///
/// Built on [InputDecorator] — the widget [TextField] uses internally to paint
/// its label, border and icons — rather than a [Container] imitating that
/// chrome. The border color, floating label and focus/disabled states therefore
/// come from the ambient [InputDecorationTheme], so this control sits flush
/// beside a real [TextFormField] in the same form and tracks the theme with it.
class SetsStepper extends StatelessWidget {
  const SetsStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 10,
  }) : assert(min <= max);

  /// The current number of sets. Callers are responsible for keeping this
  /// within [min] and [max]; the stepper only refuses to step past them.
  final int value;

  final ValueChanged<int> onChanged;

  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final disabledColor = colorScheme.onSurface.withValues(alpha: 0.38);

    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Number of Sets',
        prefixIcon: Icon(Icons.repeat),
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          IconButton(
            tooltip: 'Decrease number of sets',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_circle_outline),
            color: colorScheme.primary,
            disabledColor: disabledColor,
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(4),
            ),
            // Re-announced by screen readers each time the count changes.
            child: Semantics(
              liveRegion: true,
              child: Text(
                '$value',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Increase number of sets',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add_circle_outline),
            color: colorScheme.primary,
            disabledColor: disabledColor,
          ),
        ],
      ),
    );
  }
}
