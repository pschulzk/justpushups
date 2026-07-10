import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:justpushups/widgets/slide_route.dart';

/// Pushes a [SlideRoute] and returns the incoming page's top-left corner a few
/// frames into the transition, while it is still off-screen.
Future<Offset> entryOrigin(
  WidgetTester tester,
  SlideDirection direction,
) async {
  final navKey = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navKey,
      home: const Scaffold(body: Text('home')),
    ),
  );

  // The push Future only completes on pop, so it must not be awaited here.
  unawaited(
    navKey.currentState!.push(
      SlideRoute(
        page: const Scaffold(body: Text('pushed')),
        direction: direction,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 80));

  final origin = tester.getTopLeft(find.text('pushed'));
  await tester.pumpAndSettle();
  return origin;
}

void main() {
  // SlideDirection names the direction of travel, so each page enters from the
  // opposite edge. Mixing these up silently gives a screen the wrong motion.
  testWidgets('up enters from the bottom edge', (tester) async {
    expect((await entryOrigin(tester, SlideDirection.up)).dy, greaterThan(0));
  });

  testWidgets('down enters from the top edge', (tester) async {
    expect((await entryOrigin(tester, SlideDirection.down)).dy, lessThan(0));
  });

  testWidgets('left enters from the right edge', (tester) async {
    expect((await entryOrigin(tester, SlideDirection.left)).dx, greaterThan(0));
  });

  testWidgets('right enters from the left edge', (tester) async {
    expect((await entryOrigin(tester, SlideDirection.right)).dx, lessThan(0));
  });

  testWidgets('popping retraces the entry path backwards', (tester) async {
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navKey,
        home: const Scaffold(body: Text('home')),
      ),
    );

    unawaited(
      navKey.currentState!.push(
        SlideRoute(
          page: const Scaffold(body: Text('pushed')),
          direction: SlideDirection.left,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('pushed')).dx, 0);

    navKey.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    // It came from the right, so it must leave to the right.
    expect(tester.getTopLeft(find.text('pushed')).dx, greaterThan(0));

    await tester.pumpAndSettle();
    expect(find.text('pushed'), findsNothing);
  });
}
