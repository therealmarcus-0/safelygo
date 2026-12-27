import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'glass/glass.dart';

/// A red message box for errors shown inside a form.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.error.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.error.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: scheme.error, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

/// A big filled button that shows a spinner and ignores taps while working.
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.onPressed, required this.busy});
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = !busy && onPressed != null;
    return Pressable(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            if (enabled) BoxShadow(color: AppColors.teal.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 4), spreadRadius: -4),
          ],
        ),
        child: FilledButton(
          onPressed: busy ? null : onPressed,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: busy
                ? const SizedBox(key: ValueKey('busy'), width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(label, key: const ValueKey('label')),
          ),
        ),
      ),
    );
  }
}

/// The shield "logo" and app name. A placeholder until the real logo exists.
/// A ring of light slowly turns around it, and it glows softly.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72});
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final clock = AmbientClock.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size + 24,
          height: size + 24,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PulseGlow(
                color: scheme.primary,
                radius: size,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [scheme.primary.withValues(alpha: 0.35), scheme.primary.withValues(alpha: 0.08)],
                    ),
                  ),
                  child: Icon(Icons.shield_outlined, size: size * 0.55, color: scheme.primary),
                ),
              ),
              IgnorePointer(
                child: CustomPaint(size: Size.square(size + 12), painter: _LogoRingPainter(clock, scheme.primary)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text('SafelyGo', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        Text('Scholars University', style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

/// A thin ring of light that fades round the logo and slowly turns.
class _LogoRingPainter extends CustomPainter {
  _LogoRingPainter(this.clock, this.color) : super(repaint: clock);
  final Animation<double> clock;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawCircle(
      rect.center,
      size.width / 2 - 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          transform: GradientRotation(clock.value * 2 * pi * 4), // 4 slow turns per clock turn
          colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.9), const Color(0xFF6366F1).withValues(alpha: 0.7), color.withValues(alpha: 0)],
          stops: const [0.0, 0.45, 0.7, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_LogoRingPainter old) => old.clock != clock || old.color != color;
}

/// A password box with a show/hide eye.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.validator,
    this.onSubmitted,
    this.textInputAction,
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      autocorrect: false,
      enableSuggestions: false,
      validator: widget.validator,
      onFieldSubmitted: widget.onSubmitted,
      textInputAction: widget.textInputAction,
      autofillHints: const [AutofillHints.password],
      decoration: InputDecoration(
        labelText: widget.label,
        suffixIcon: IconButton(
          tooltip: _hidden ? 'Show password' : 'Hide password',
          icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
    );
  }
}

/// A card heading: a small teal icon and a title.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
      ),
      const SizedBox(width: 10),
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
    ]);
  }
}
