import 'package:flutter/material.dart';

import 'motion.dart';

/// A number (or time like "4:07") whose digits roll like an odometer when the
/// value changes. Only the characters that changed roll.
///
/// With motion off it is just plain [Text], so it reads the same to a screen
/// reader and in tests.
class RollingNumber extends StatelessWidget {
  const RollingNumber(this.value, {super.key, this.style, this.duration = const Duration(milliseconds: 520)});

  final String value;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    // Tabular figures: every digit is the same width, so the number does not jiggle.
    final base = DefaultTextStyle.of(context).style.merge(style);
    final textStyle = base.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    if (!motionOn(context)) return Text(value, style: textStyle);

    final chars = value.characters.toList();
    return Semantics(
      label: value,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < chars.length; i++)
            // Keyed by place counted from the right, so the ones digit stays the
            // ones digit even when the number gets longer (9 -> 10).
            _RollingChar(key: ValueKey(chars.length - i), char: chars[i], style: textStyle, duration: duration),
        ],
      ),
    );
  }
}

class _RollingChar extends StatelessWidget {
  const _RollingChar({super.key, required this.char, required this.style, required this.duration});
  final String char;
  final TextStyle style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final current = ValueKey(char);
    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final incoming = child.key == current;
          // The new digit rises from below; the old one leaves upwards.
          final offset = Tween<Offset>(
            begin: incoming ? const Offset(0, 1) : const Offset(0, -1),
            end: Offset.zero,
          ).animate(animation);
          return SlideTransition(position: offset, child: FadeTransition(opacity: animation, child: child));
        },
        child: Text(char, key: current, style: style),
      ),
    );
  }
}
