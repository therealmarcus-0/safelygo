import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'glass_shaders.dart';
import 'motion.dart';

/// The two glass colors: a cool blue-navy that lets the colors behind show through.
const _glassTop = Color(0xFF27426A);
const _glassBottom = Color(0xFF0F1B2D);

/// A frosted-glass panel: blurs what is behind it, tints it navy, and draws a
/// bright rim plus a slow glint of light. With [liquid] it also bends the picture
/// near its edges like thick glass (only on phones that support it; anywhere else
/// it is just frosted glass).
///
/// Use this for a few big things (navigation bar, sheets, headers). For long
/// lists of small things use [FauxGlass], which skips the blur to stay fast.
class GlassPanel extends StatefulWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 22,
    this.liquid = false,
    this.padding,
    this.blur = 20,
    this.tint,
  });

  final Widget child;
  final double radius;
  final bool liquid;
  final EdgeInsetsGeometry? padding;
  final double blur;

  /// Optional color mixed into the glass (for example a status color).
  final Color? tint;

  @override
  State<GlassPanel> createState() => _GlassPanelState();
}

class _GlassPanelState extends State<GlassPanel> {
  ui.FragmentShader? _lens;
  double? _lensRadius;

  @override
  void initState() {
    super.initState();
    if (widget.liquid) {
      GlassShaders.load();
      GlassShaders.ready.addListener(_shaderReady);
    }
  }

  @override
  void didUpdateWidget(GlassPanel old) {
    super.didUpdateWidget(old);
    if (widget.liquid && !old.liquid) {
      GlassShaders.load();
      GlassShaders.ready.addListener(_shaderReady);
    } else if (!widget.liquid && old.liquid) {
      GlassShaders.ready.removeListener(_shaderReady);
    }
  }

  void _shaderReady() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    GlassShaders.ready.removeListener(_shaderReady);
    _lens?.dispose();
    super.dispose();
  }

  /// The lens shader for this radius (made once, remade only if the radius changes).
  ui.FragmentShader? _lensFor(double radius) {
    if (!widget.liquid || !GlassShaders.ready.value) return null;
    if (_lens == null || _lensRadius != radius) {
      _lens?.dispose();
      _lens = GlassShaders.refraction(radius: radius, bevel: (radius * 0.9).clamp(10, 26).toDouble());
      _lensRadius = radius;
    }
    return _lens;
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.radius;
    final blur = ui.ImageFilter.blur(sigmaX: widget.blur, sigmaY: widget.blur, tileMode: TileMode.clamp);
    final lens = _lensFor(radius);
    // compose(outer, inner): the blur runs first, then the lens bends the blurred picture.
    final filter = lens == null ? blur : ui.ImageFilter.compose(outer: ui.ImageFilter.shader(lens), inner: blur);

    final clock = AmbientClock.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter.grouped(
        filter: filter,
        child: CustomPaint(
          painter: _FillPainter(radius: radius, tint: widget.tint, opacity: 1),
          foregroundPainter: _RimPainter(radius: radius, tint: widget.tint, clock: clock),
          // A see-through Material, so buttons and list rows inside can show their
          // tap ripple ON TOP of the glass instead of hidden under it.
          child: Material(
            type: MaterialType.transparency,
            child: widget.padding == null ? widget.child : Padding(padding: widget.padding!, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Glass-looking panel with no blur: cheap enough for every card in a long list.
class FauxGlass extends StatelessWidget {
  const FauxGlass({
    super.key,
    required this.child,
    this.radius = 16,
    this.padding,
    this.tint,
    this.onTap,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final Color? tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget content = padding == null ? child : Padding(padding: padding!, child: child);
    if (onTap != null) {
      content = InkWell(borderRadius: BorderRadius.circular(radius), onTap: onTap, child: content);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CustomPaint(
        painter: _FillPainter(radius: radius, tint: tint, opacity: 1.35),
        foregroundPainter: _RimPainter(radius: radius, tint: tint),
        child: Material(type: MaterialType.transparency, child: content),
      ),
    );
  }
}

/// The tinted translucent fill behind a panel's content.
class _FillPainter extends CustomPainter {
  _FillPainter({required this.radius, required this.tint, required this.opacity});
  final double radius;
  final Color? tint;
  final double opacity; // 1 for real glass; higher = more solid (used without blur)

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    Color mix(Color base, double alpha) {
      final a = (alpha * opacity).clamp(0.0, 1.0);
      final c = tint == null ? base : Color.lerp(base, tint, 0.18)!;
      return c.withValues(alpha: a);
    }

    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [mix(_glassTop, 0.46), mix(_glassBottom, 0.50)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_FillPainter old) => old.radius != radius || old.tint != tint || old.opacity != opacity;
}

/// The bright edge, the soft light across the top, and (if a clock is given) a
/// glint of light that slides across now and then. Drawn on top of the content,
/// but it never blocks touches.
class _RimPainter extends CustomPainter {
  _RimPainter({required this.radius, required this.tint, this.clock}) : super(repaint: clock);
  final double radius;
  final Color? tint;
  final Animation<double>? clock;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius)).deflate(0.6);

    canvas.save();
    canvas.clipRRect(rrect);

    // Soft light across the top third, like a reflection of the sky.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF)],
          stops: [0, 0.5],
        ).createShader(rect),
    );

    // A glint sliding diagonally across, for part of each turn of the clock.
    final turn = clock == null ? 1.0 : (clock!.value * 4) % 1; // every 12 seconds
    final progress = turn / 0.4;
    if (clock != null && progress <= 1) {
      final centre = -0.25 + 1.5 * progress;
      double stop(double v) => v.clamp(0.0, 1.0);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-1, -0.4),
            end: const Alignment(1, 0.4),
            colors: const [Color(0x00FFFFFF), Color(0x24FFFFFF), Color(0x00FFFFFF)],
            stops: [stop(centre - 0.16), stop(centre), stop(centre + 0.16)],
          ).createShader(rect),
      );
    }
    canvas.restore();

    // The rim: bright on the top-left edge, faint along the bottom-right.
    final rimColor = tint == null ? Colors.white : Color.lerp(Colors.white, tint, 0.35)!;
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            rimColor.withValues(alpha: 0.65),
            rimColor.withValues(alpha: 0.08),
            rimColor.withValues(alpha: 0.28),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) => old.radius != radius || old.tint != tint || old.clock != clock;
}

/// A drop-in for `Card` that is real frosted glass. Padding is up to the child,
/// exactly like a Card.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.radius = 22});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => GlassPanel(radius: radius, child: child);
}
