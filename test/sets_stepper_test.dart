import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:justpushups/widgets/sets_stepper.dart';

/// Hosts a [SetsStepper] and owns its value, the way a real screen does.
Widget _host({
  int initial = 3,
  int min = 1,
  int max = 10,
  ThemeData? theme,
  void Function(int)? onChanged,
}) {
  return MaterialApp(
    theme: theme,
    home: Scaffold(
      body: _HostState(
        initial: initial,
        min: min,
        max: max,
        onChanged: onChanged,
      ),
    ),
  );
}

class _HostState extends StatefulWidget {
  const _HostState({
    required this.initial,
    required this.min,
    required this.max,
    this.onChanged,
  });

  final int initial;
  final int min;
  final int max;
  final void Function(int)? onChanged;

  @override
  State<_HostState> createState() => _HostStateState();
}

class _HostStateState extends State<_HostState> {
  late int _value = widget.initial;

  @override
  Widget build(BuildContext context) => SetsStepper(
    value: _value,
    min: widget.min,
    max: widget.max,
    onChanged: (next) {
      widget.onChanged?.call(next);
      setState(() => _value = next);
    },
  );
}

Finder _decrement() => find.byTooltip('Decrease number of sets');
Finder _increment() => find.byTooltip('Increase number of sets');

/// The [IconButton] wrapping the tooltip that [tip] matches.
IconButton _button(WidgetTester tester, Finder tip) =>
    tester.widget<IconButton>(
      find.ancestor(of: tip, matching: find.byType(IconButton)),
    );

void main() {
  group('SetsStepper', () {
    testWidgets('renders the label and the current value', (tester) async {
      await tester.pumpWidget(_host(initial: 4));

      expect(find.text('Number of Sets'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
    });

    testWidgets('is a real form field, not a container imitating one', (
      tester,
    ) async {
      await tester.pumpWidget(_host());

      final decorator = tester.widget<InputDecorator>(
        find.byType(InputDecorator),
      );
      expect(decorator.decoration.border, isA<OutlineInputBorder>());
      expect(decorator.decoration.labelText, 'Number of Sets');
    });

    testWidgets('increment and decrement step the value by one', (
      tester,
    ) async {
      final seen = <int>[];
      await tester.pumpWidget(_host(initial: 3, onChanged: seen.add));

      await tester.tap(_increment());
      await tester.pump();
      expect(find.text('4'), findsOneWidget);

      await tester.tap(_decrement());
      await tester.pump();
      expect(find.text('3'), findsOneWidget);

      expect(seen, [4, 3]);
    });

    testWidgets('decrement is disabled at the minimum', (tester) async {
      await tester.pumpWidget(_host(initial: 1, min: 1));

      expect(_button(tester, _decrement()).onPressed, isNull);
      expect(_button(tester, _increment()).onPressed, isNotNull);
    });

    testWidgets('increment is disabled at the maximum', (tester) async {
      await tester.pumpWidget(_host(initial: 10, max: 10));

      expect(_button(tester, _increment()).onPressed, isNull);
      expect(_button(tester, _decrement()).onPressed, isNotNull);
    });

    testWidgets('cannot be stepped past its bounds', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(
        _host(initial: 2, min: 1, max: 3, onChanged: seen.add),
      );

      await tester.tap(_decrement());
      await tester.pump();
      await tester.tap(_decrement(), warnIfMissed: false);
      await tester.pump();
      expect(find.text('1'), findsOneWidget);

      await tester.tap(_increment());
      await tester.pump();
      await tester.tap(_increment());
      await tester.pump();
      await tester.tap(_increment(), warnIfMissed: false);
      await tester.pump();
      expect(find.text('3'), findsOneWidget);

      expect(seen, [1, 2, 3]);
    });

    testWidgets('takes its accent color from the theme, not a constant', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          theme: ThemeData(
            colorScheme: const ColorScheme.dark(primary: Colors.green),
          ),
        ),
      );

      final value = tester.widget<Text>(find.text('3'));
      expect(value.style?.color, Colors.green);
    });

    // InputDecorator loosens the constraints it passes to its child, so an
    // over-wide Row spills silently instead of raising a RenderFlex overflow.
    // Compare painted bounds rather than waiting for an exception.
    testWidgets('keeps its controls inside the field on the narrowest phone', (
      tester,
    ) async {
      // iPhone SE, minus the screen and card padding the stepper sits inside.
      tester.view.physicalSize = const Size(320 * 3, 568 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(32),
              // Two digits is the widest the value ever gets.
              child: _HostState(initial: 10, min: 1, max: 10),
            ),
          ),
        ),
      );

      final field = tester.getRect(find.byType(SetsStepper));
      final leftmost = tester.getRect(
        find.ancestor(of: _decrement(), matching: find.byType(IconButton)),
      );
      final rightmost = tester.getRect(
        find.ancestor(of: _increment(), matching: find.byType(IconButton)),
      );

      expect(leftmost.left, greaterThanOrEqualTo(field.left));
      expect(rightmost.right, lessThanOrEqualTo(field.right));
    });

    testWidgets('exposes both steppers to screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host());

      expect(_decrement(), findsOneWidget);
      expect(_increment(), findsOneWidget);

      handle.dispose();
    });
  });
}
