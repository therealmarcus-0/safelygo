import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/app_services.dart';
import '../../widgets/common.dart';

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
    return Card(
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
          const Icon(Icons.circle, color: Color(0xFF22C55E), size: 14),
          const SizedBox(width: 8),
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
            return Text(
              '${share.untilArrive ? 'Until you arrive, at most ' : ''}${_countdown(left)} left '
              '(ends ${formatDateTime(share.expiresAt)})',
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
