import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:justpushups/widgets/max_reps_field.dart';

Widget _host({
  required TextEditingController controller,
  TargetPlatform platform = TargetPlatform.iOS,
  void Function(String)? onChanged,
}) {
  return MaterialApp(
    theme: ThemeData(platform: platform),
    home: Scaffold(
      body: MaxRepsField(controller: controller, onChanged: onChanged),
    ),
  );
}

Finder _doneBar() => find.widgetWithText(TextButton, 'Done');
Finder _clearButton() => find.byTooltip('Clear');

void main() {
  group('MaxRepsField', () {
    testWidgets('accepts digits and rejects everything else', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(controller: controller));

      await tester.enterText(find.byType(TextFormField), '2a5.-x');
      expect(controller.text, '25');
    });

    testWidgets('asks for a number pad with no sign and no decimal', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(controller: controller));

      // This is what maps to UIKeyboardTypeNumberPad on iOS, and therefore
      // what leaves the keyboard with no return key.
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.keyboardType, TextInputType.numberWithOptions());
    });

    group('clear button', () {
      testWidgets('is hidden while the field is empty', (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller: controller));

        expect(_clearButton(), findsNothing);
      });

      testWidgets('appears once there is text', (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller: controller));

        await tester.enterText(find.byType(TextFormField), '25');
        await tester.pump();

        expect(_clearButton(), findsOneWidget);
      });

      testWidgets('empties the field and reports the change', (tester) async {
        final controller = TextEditingController(text: '25');
        addTearDown(controller.dispose);
        final seen = <String>[];
        await tester.pumpWidget(
          _host(controller: controller, onChanged: seen.add),
        );

        await tester.tap(_clearButton());
        await tester.pump();

        expect(controller.text, isEmpty);
        // Clearing programmatically does not fire onChanged, so the widget
        // must report it explicitly or the workout preview goes stale.
        expect(seen, ['']);
        expect(_clearButton(), findsNothing);
      });
    });

    group('keyboard Done bar', () {
      testWidgets('is absent until the field takes focus', (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller: controller));

        expect(_doneBar(), findsNothing);
      });

      testWidgets('appears on focus and dismisses the keyboard on tap', (
        tester,
      ) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller: controller));

        await tester.tap(find.byType(TextFormField));
        await tester.pumpAndSettle();
        expect(_doneBar(), findsOneWidget);

        await tester.tap(_doneBar());
        await tester.pumpAndSettle();

        expect(_doneBar(), findsNothing);
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.focusNode?.hasFocus, isFalse);
      });

      testWidgets('is iOS-only; Android has its own IME action key', (
        tester,
      ) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _host(controller: controller, platform: TargetPlatform.android),
        );

        await tester.tap(find.byType(TextFormField));
        await tester.pumpAndSettle();

        expect(_doneBar(), findsNothing);
      });

      testWidgets('is torn down when the field is disposed while focused', (
        tester,
      ) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller: controller));

        await tester.tap(find.byType(TextFormField));
        await tester.pumpAndSettle();
        expect(_doneBar(), findsOneWidget);

        // Replace the whole subtree, as popping the settings route would.
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: SizedBox())),
        );
        await tester.pumpAndSettle();

        expect(_doneBar(), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });

    group('validator', () {
      String? validate(WidgetTester tester) {
        final field = tester.widget<TextFormField>(find.byType(TextFormField));
        return field.validator!(field.controller!.text);
      }

      testWidgets('rejects empty, zero and non-numeric; accepts a positive', (
        tester,
      ) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller: controller));

        expect(validate(tester), 'Please enter your maximum push-ups');

        controller.text = '0';
        await tester.pump();
        expect(validate(tester), 'Please enter a valid number');

        controller.text = '25';
        await tester.pump();
        expect(validate(tester), isNull);
      });
    });
  });
}
