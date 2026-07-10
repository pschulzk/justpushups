import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The "Maximum Push-ups" number field, shared by onboarding and settings.
///
/// On iOS a non-signed, non-decimal [TextInputType.numberWithOptions] resolves
/// to `UIKeyboardTypeNumberPad`, which carries no return key. [TextInputAction]
/// therefore renders nothing and [TextFormField.onFieldSubmitted] never fires,
/// and Flutter's default tap-outside action deliberately keeps focus on mobile
/// touch events. Left alone, the keyboard would have no way to close. So on iOS
/// the field raises its own "Done" accessory bar above the keyboard, the way
/// native number-pad screens do. Android's numeric IME has its own action key,
/// so the bar is iOS-only.
class MaxRepsField extends StatefulWidget {
  const MaxRepsField({super.key, required this.controller, this.onChanged});

  final TextEditingController controller;

  /// Called on every edit, including when the field is cleared.
  final ValueChanged<String>? onChanged;

  @override
  State<MaxRepsField> createState() => _MaxRepsFieldState();
}

class _MaxRepsFieldState extends State<MaxRepsField> {
  final _focusNode = FocusNode();
  OverlayEntry? _doneBar;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChanged);
    widget.controller.addListener(_handleTextChanged);
  }

  @override
  void dispose() {
    _removeDoneBar();
    widget.controller.removeListener(_handleTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  /// Rebuilds so the clear button can appear and disappear with the text.
  void _handleTextChanged() {
    if (mounted) setState(() {});
  }

  void _handleFocusChanged() {
    if (_focusNode.hasFocus) {
      _insertDoneBar();
    } else {
      _removeDoneBar();
    }
  }

  void _insertDoneBar() {
    if (_doneBar != null) return;
    if (Theme.of(context).platform != TargetPlatform.iOS) return;

    _doneBar = OverlayEntry(
      builder: (context) => Positioned(
        left: 0,
        right: 0,
        // Rides up and down with the keyboard.
        bottom: MediaQuery.viewInsetsOf(context).bottom,
        child: _KeyboardDoneBar(onPressed: _focusNode.unfocus),
      ),
    );
    Overlay.of(context).insert(_doneBar!);
  }

  void _removeDoneBar() {
    _doneBar?.remove();
    _doneBar = null;
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      focusNode: _focusNode,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: false,
        signed: false,
      ),
      textInputAction: TextInputAction.done,
      autocorrect: false,
      enableSuggestions: false,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: 'Maximum Push-ups',
        hintText: 'How many can you do in one set?',
        border: const OutlineInputBorder(),
        prefixIcon: const Icon(Icons.fitness_center),
        suffixIcon: widget.controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.clear),
                onPressed: () {
                  widget.controller.clear();
                  // Clearing programmatically does not fire onChanged.
                  widget.onChanged?.call('');
                },
              ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please enter your maximum push-ups';
        }
        final parsed = int.tryParse(value);
        if (parsed == null || parsed <= 0) {
          return 'Please enter a valid number';
        }
        return null;
      },
      onChanged: widget.onChanged,
      onFieldSubmitted: (_) => _focusNode.unfocus(),
    );
  }
}

/// An iOS-style accessory bar that sits directly above the keyboard.
class _KeyboardDoneBar extends StatelessWidget {
  const _KeyboardDoneBar({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      child: Container(
        height: 44,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: theme.dividerColor)),
        ),
        child: TextButton(
          onPressed: onPressed,
          child: const Text(
            'Done',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
