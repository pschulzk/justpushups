import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:justpushups/screens/splash_screen.dart';

void main() {
  testWidgets('splash screen shows branding, then advances', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SplashScreen(nextScreen: Placeholder())),
    );

    expect(find.text('JUST PUSH-UPS'), findsOneWidget);
    expect(find.byType(Placeholder), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.byType(Placeholder), findsOneWidget);
  });
}
