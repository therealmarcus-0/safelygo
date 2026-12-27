import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/app_services.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/glass/glass.dart';

/// One choice in the timer row.
class _Timer {
  const _Timer(this.label, this.minutes, {this.untilArrive = false});
  final String label;
  final int minutes;
  final bool untilArrive;
}

const _timers = [
  _Timer('15 min', 15),
  _Timer('30 min', 30),
  _Timer('1 hour', 60),
  _Timer('2 hours', 120),
  _Timer('Until I arrive', 120, untilArrive: true), // still ends after 2 hours at most
];

/// Start, watch and stop location sharing. Off by default; ends by itself.
class SharingCard extends StatefulWidget {
  const SharingCard({super.key, required this.services, required this.refresh});
  final AppServices services;
  final ValueNotifier<int> refresh;

  @override
  State<SharingCard> createState() => _SharingCardState();
}

class _SharingCardState extends State<SharingCard> {
  late Future<List<Place>> _places = widget.services.places.list();
  ShareMode _mode = ShareMode.demo;
  String? _placeId;
  _Timer _timer = _timers[1];
  String? _formError;

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_reload);
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _places = widget.services.places.list();
    });
  }

  Future<void> _start(List<Place> buildings) async {
    if (_placeId == null) {
      setState(() => _formError = 'Pick the building you are in right now.');
      return;
    }
    setState(() => _formError = null);

    // Check at the moment of starting, so a contact accepted a minute ago counts.
    try {
      final links = await widget.services.trustedContacts.list();
      final anyone = links.any((l) => l.direction == ContactDirection.iShareWithThem && l.accepted);
      if (!anyone) {
        if (mounted) {
          setState(() => _formError =
              'No one can see you yet. Add a trusted contact above, and wait for them to accept.');
        }
        return;
      }
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _formError = e.message);
      return;
    }

    final start = buildings.firstWhere((p) => p.id == _placeId);
    await widget.services.sharing.start(
      minutes: _timer.minutes,
      untilArrive: _timer.untilArrive,
      mode: _mode,
      start: start,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sharing = widget.services.sharing;
    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ListenableBuilder(
          listenable: sharing,
          builder: (context, _) {
            final share = sharing.current;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(icon: Icons.share_location, title: 'Location sharing'),
                const SizedBox(height: 8),
                if (share == null) _setup(context) else _running(context, share),
                if (sharing.error != null) ...[const SizedBox(height: 8), ErrorBanner(sharing.error!)],
              ],
            );
          },
        ),
      ),
    );
  }

  // ----------------------------------------------------------- not sharing

  Widget _setup(BuildContext context) {
    final sharing = widget.services.sharing;
    return FutureBuilder<List<Place>>(
      future: _places,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Row(children: [
            const Expanded(child: Text('Could not load the campus buildings.')),
            TextButton(onPressed: _reload, child: const Text('Retry')),
          ]);
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final buildings = snapshot.data!.where((p) => p.isBuilding).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Sharing is off. Turn it on to let your trusted contacts see where you are on the map.',
                style: TextStyle(fontSize: 12, color: Colors.white70)),
            const SizedBox(height: 12),
            SegmentedButton<ShareMode>(
              segments: const [
                ButtonSegment(value: ShareMode.live, icon: Icon(Icons.my_location), label: Text('Live')),
                ButtonSegment(value: ShareMode.demo, icon: Icon(Icons.touch_app_outlined), label: Text('Demo')),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
            const SizedBox(height: 4),
            Text(
              _mode == ShareMode.live
                  ? 'Live: your pin follows how you really move while SafelyGo is open.'
                  : 'Demo: you place your pin yourself by tapping the map. Contacts see it marked DEMO.',
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _placeId,
              decoration: const InputDecoration(labelText: 'Building you are in now'),
              items: [for (final p in buildings) DropdownMenuItem(value: p.id, child: Text(p.name))],
              onChanged: (v) => setState(() => _placeId = v),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final t in _timers)
                  ChoiceChip(
                    label: Text(t.label),
                    selected: _timer == t,
                    onSelected: (_) => setState(() => _timer = t),
                  ),
              ],
            ),
            if (_formError != null) ...[const SizedBox(height: 8), ErrorBanner(_formError!)],
            const SizedBox(height: 12),
            BusyButton(
              label: 'Start sharing',
              busy: sharing.busy,
              onPressed: () => _start(buildings),
            ),
          ],
        );
      },
    );
  }

  // --------------------------------------------------------------- sharing

  Widget _running(BuildContext context, LocationShare share) {
    final sharing = widget.services.sharing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const _LiveDot(),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Sharing is ON (${share.mode.label})',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ]),
        const SizedBox(height: 8),
        // A once-a-second clock for the countdown. It disappears with this view.
        StreamBuilder<int>(
          stream: Stream.periodic(const Duration(seconds: 1), (i) => i),
          builder: (context, _) {
            final left = share.expiresAt.difference(DateTime.now());
            return Column(
              children: [
                // The ring drains as time runs out; the digits roll each second.
                Center(child: _CountdownRing(left: left)),
                const SizedBox(height: 8),
                Text(
                  '${share.untilArrive ? 'Until you arrive, at most ' : ''}${_countdown(left)} left '
                  '(ends ${formatDateTime(share.expiresAt)})',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 4),
        Text(
          share.mode == ShareMode.demo
              ? 'Open the Map tab and tap where you are to move your pin (or hold your pin and drag it).'
              : 'Your pin follows your real movement while SafelyGo is open.',
          style: const TextStyle(fontSize: 12, color: Colors.white70),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('stop-sharing'),
          icon: const Icon(Icons.stop_circle_outlined),
          label: Text(share.untilArrive ? "I've arrived: stop sharing" : 'Stop sharing'),
          onPressed: sharing.stop,
        ),
      ],
    );
  }
}

String _countdown(Duration d) {
  if (d.isNegative) return '0:00';
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '${d.inMinutes}:$s';
}

/// The timer choices, used to guess how big the ring was when it started.
/// (The app does not keep the start time, so the ring is scaled to the smallest
/// timer that is long enough for the time left.)
const _ringSizesInMinutes = [15, 30, 60, 120];

/// A ring that drains as the share runs out, with the time left rolling in the middle.
class _CountdownRing extends StatelessWidget {
  const _CountdownRing({required this.left});
  final Duration left;

  @override
  Widget build(BuildContext context) {
    final secondsLeft = max(0, left.inSeconds);
    final total = _ringSizesInMinutes.firstWhere((m) => m * 60 >= secondsLeft, orElse: () => 120) * 60;
    final fraction = (secondsLeft / total).clamp(0.0, 1.0);
    // Teal while there is plenty of time, amber when it gets short, red at the very end.
    final color = fraction > 0.25 ? AppColors.teal : (fraction > 0.1 ? AppColors.amber : AppColors.statusNew);

    Widget ring(double value) => CustomPaint(painter: _RingPainter(value, color), size: const Size.square(150));

    return SizedBox(
      width: 150,
      height: 150,
      child: Stack(
        alignment: Alignment.center,
        children: [
          motionOn(context)
              // Glide smoothly between one second and the next.
              ? TweenAnimationBuilder<double>(
                  tween: Tween(end: fraction),
                  duration: const Duration(seconds: 1),
                  builder: (context, value, _) => ring(value),
                )
              : ring(fraction),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Scales down if the digits are too wide for the ring (for example when the
              // phone's text size is set very large).
              SizedBox(
                width: 104,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: RollingNumber(_countdown(left), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                ),
              ),
              const Text('remaining', style: TextStyle(fontSize: 12, color: Colors.white60)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.color);
  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(10);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..color = Colors.white.withValues(alpha: 0.10);
    canvas.drawArc(arcRect, 0, 2 * pi, false, track);
    if (fraction <= 0) return;
    final sweep = 2 * pi * fraction;
    // Soft glow under the bright arc.
    canvas.drawArc(
      arcRect,
      -pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawArc(
      arcRect,
      -pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction || old.color != color;
}

/// A green dot with a ring that spreads out from it: "live".
class _LiveDot extends StatelessWidget {
  const _LiveDot();

  @override
  Widget build(BuildContext context) {
    final clock = AmbientClock.of(context);
    return SizedBox(
      width: 20,
      height: 20,
      child: AnimatedBuilder(
        animation: clock,
        builder: (context, _) {
          final spread = (clock.value * 16) % 1; // a new ripple every 3 seconds
          return CustomPaint(painter: _DotPainter(spread));
        },
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  _DotPainter(this.spread);
  final double spread;

  @override
  void paint(Canvas canvas, Size size) {
    const green = Color(0xFF22C55E);
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      5 + 5 * spread,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = green.withValues(alpha: 0.6 * (1 - spread)),
    );
    canvas.drawCircle(c, 5, Paint()..color = green);
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.spread != spread;
}
