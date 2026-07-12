import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:justpushups/theme/app_colors.dart';

void main() {
  const appColors = AppColors(
    success: Colors.green,
    onSuccess: Colors.white,
    danger: Colors.red,
  );

  // A scheme whose secondary is distinct from success and danger, so the
  // "warning" tier can't be confused with either neighbour.
  const scheme = ColorScheme.dark(
    primary: Colors.blue,
    secondary: Colors.orange,
    error: Colors.red,
  );

  group('forCompletionRate', () {
    test('a met or beaten goal is success', () {
      expect(appColors.forCompletionRate(100, scheme), appColors.success);
      expect(appColors.forCompletionRate(150, scheme), appColors.success);
    });

    test('a near miss is the warning accent', () {
      expect(appColors.forCompletionRate(75, scheme), scheme.secondary);
      expect(appColors.forCompletionRate(99, scheme), scheme.secondary);
    });

    test('a real shortfall is danger', () {
      expect(appColors.forCompletionRate(74, scheme), appColors.danger);
      expect(appColors.forCompletionRate(0, scheme), appColors.danger);
    });

    test('the tier boundaries fall on 100 and 75', () {
      // Pinning the thresholds: home and history both color their badges by
      // this, so a shifted boundary would recolor the whole history list.
      expect(appColors.forCompletionRate(99.999, scheme), scheme.secondary);
      expect(appColors.forCompletionRate(74.999, scheme), appColors.danger);
    });
  });

  group('as a ThemeExtension', () {
    test('lerp holds each endpoint at t=0 and t=1', () {
      const other = AppColors(
        success: Colors.teal,
        onSuccess: Colors.black,
        danger: Colors.pink,
      );

      // Color.lerp returns a plain Color, so compare ARGB rather than identity
      // (Colors.green is a MaterialColor and would fail a type-strict ==).
      expect(
        appColors.lerp(other, 0).success.toARGB32(),
        appColors.success.toARGB32(),
      );
      expect(
        appColors.lerp(other, 1).success.toARGB32(),
        other.success.toARGB32(),
      );
    });

    test('copyWith replaces only the named field', () {
      final changed = appColors.copyWith(danger: Colors.pink);
      expect(changed.danger, Colors.pink);
      expect(changed.success, appColors.success);
    });
  });

  group('context fallback', () {
    testWidgets('reads the extension from the theme when present', (
      tester,
    ) async {
      late AppColors read;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: const [appColors]),
          home: Builder(
            builder: (context) {
              read = context.appColors;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(read.success, appColors.success);
    });

    testWidgets('falls back to the app defaults when the theme omits it', (
      tester,
    ) async {
      late AppColors read;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              read = context.appColors;
              return const SizedBox();
            },
          ),
        ),
      );
      // Never null: a screen that reads context.appColors must still render.
      expect(read.success, Colors.green);
      expect(read.danger, Colors.red);
    });
  });
}
