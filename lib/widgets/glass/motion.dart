import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Is motion allowed? It is off when the phone's "Remove animations" setting is
/// on (and in our tests). Everything that loops forever checks this, so people
/// who get dizzy from motion see a calm, still screen.
bool motionOn(BuildContext context) => !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

/// Where the slow background motion "rests" when motion is off: a nice still frame.
const ambientRestPhase = 0.12;

/// One slow clock (0 to 1, then it starts again) shared by everything that moves
/// by itself: the aurora behind the screens, the glint on glass, swaying trees
/// and shimmering water on the map. One clock keeps it all in step and cheap.
class AmbientClock extends StatefulWidget {
  const AmbientClock({super.key, required this.child});
  final Widget child;

  /// How long one full turn takes. Effects use whole multiples of the clock
  /// (sin(2π × 3 × t)), so they join up seamlessly when it starts again.
  static const period = Duration(seconds: 48);

  /// The clock for this part of the app. Without an [AmbientClock] above it,
  /// it stands still.
  static Animation<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AmbientScope>()?.animation ??
      const AlwaysStoppedAnimation(ambientRestPhase);

  @override
  State<AmbientClock> createState() => _AmbientClockState();
}

class _AmbientClockState extends State<AmbientClock> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: AmbientClock.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionOn(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = ambientRestPhase;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AmbientScope(animation: _controller, child: widget.child);
}

class _AmbientScope extends InheritedWidget {
  const _AmbientScope({required this.animation, required super.child});
  final Animation<double> animation;

  @override
  bool updateShouldNotify(_AmbientScope old) => animation != old.animation;
}

/// `someWidget.enter(context, delay: ...)` fades and slides it in when it first
/// appears. With motion off it returns the widget unchanged.
extension GlassEnter on Widget {
  Widget enter(BuildContext context, {Duration delay = Duration.zero, double slide = 0.08}) {
    if (!motionOn(context)) return this;
    return animate(delay: delay)
        .fadeIn(duration: 420.ms, curve: Curves.easeOutCubic)
        .slideY(begin: slide, end: 0, duration: 520.ms, curve: Curves.easeOutCubic);
  }
}
