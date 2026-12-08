import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Builds a Cupertino-style slide transition with rounded corners while
/// animating, giving every page push a smooth sheet-like feel.
Route<T> roundedPageRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final slide = Tween<Offset>(
        begin: const Offset(1.0, 0.0),
        end: Offset.zero,
      ).animate(curved);
      final radius = (1.0 - curved.value) * 28.0;

      return SlideTransition(
        position: slide,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: child,
        ),
      );
    },
  );
}

/// Standard Cupertino route alias for consistent iOS-style swipe-back navigation.
Route<T> cupertinoRoundedRoute<T>(Widget page) {
  return CupertinoPageRoute<T>(builder: (_) => page);
}
