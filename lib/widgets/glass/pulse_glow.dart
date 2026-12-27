import 'dart:math';

import 'package:flutter/material.dart';

import 'motion.dart';

/// A soft colored glow around [child] that slowly swells and fades, like a
/// heartbeat. Used on the emergency call button. Still when motion is off.
class PulseGlow extends StatelessWidget {
  const PulseGlow({super.key, required this.color, required this.child, this.radius = 16});
  final Color color;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final clock = AmbientClock.of(context);
    return AnimatedBuilder(
      animation: clock,
      child: child,
      builder: (context, child) {
        // 8 beats per turn of the clock = one beat every 6 seconds.
        final beat = 0.5 + 0.5 * sin(2 * pi * 8 * clock.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.22 + 0.28 * beat),
                blurRadius: 14 + 16 * beat,
                spreadRadius: -2 + 3 * beat,
              ),
            ],
          ),
          child: child,
        );
      },
    );
  }
}
