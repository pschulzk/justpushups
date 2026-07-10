import 'package:flutter/material.dart';

class SlideRoute extends PageRouteBuilder<void> {
  final Widget page;
  final SlideDirection direction;

  SlideRoute({required this.page, this.direction = SlideDirection.up})
    : super(
        pageBuilder: (context, animation, secondaryAnimation) => page,
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 400),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          Offset begin;
          switch (direction) {
            case SlideDirection.up:
              begin = const Offset(0.0, 1.0);
              break;
            case SlideDirection.down:
              begin = const Offset(0.0, -1.0);
              break;
            case SlideDirection.left:
              begin = const Offset(1.0, 0.0);
              break;
            case SlideDirection.right:
              begin = const Offset(-1.0, 0.0);
              break;
          }

          const end = Offset.zero;
          final curve = Curves.easeOutCubic;

          var tween = Tween(
            begin: begin,
            end: end,
          ).chain(CurveTween(curve: curve));

          var offsetAnimation = animation.drive(tween);

          return SlideTransition(position: offsetAnimation, child: child);
        },
      );
}

/// The direction the incoming page *travels*, not the edge it emerges from.
/// A page therefore enters from the edge opposite its direction, and on pop
/// retraces the same path backwards.
enum SlideDirection {
  /// Enters from the bottom edge, moving up.
  up,

  /// Enters from the top edge, moving down.
  down,

  /// Enters from the right edge, moving left.
  left,

  /// Enters from the left edge, moving right.
  right,
}
