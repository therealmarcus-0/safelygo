import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/app_services.dart';
import '../../theme.dart';
import '../../widgets/glass/glass.dart';
import 'campus_ambient_painter.dart';
import 'campus_layout.dart';
import 'campus_painter.dart';

/// Normal shows report pins. Security also shows safety spots (blue light
/// phones, the safety office), resolved reports, and glows on busy buildings.
enum MapMode { normal, security }

const _pinSize = 30.0;
const _focusZoom = 2.6;

/// How big the map drawing is inside a given screen area (fits and centers).
Size canvasSizeFor(Size viewport) {
  final width = viewport.width < viewport.height * mapAspectRatio
      ? viewport.width
      : viewport.height * mapAspectRatio;
  return Size(width, width / mapAspectRatio);
}

/// Screen 2: the campus map.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late Future<List<Place>> _places = widget.services.places.list();
  late Stream<List<Report>> _reports = widget.services.reports.watch();
  final _view = TransformationController();
  final _query = TextEditingController();

  MapMode _mode = MapMode.normal;
  String? _highlightId;
  bool _searchOpen = false;
  Size _viewport = Size.zero;

  // People who are sharing their location with me, kept live.
  StreamSubscription<List<LocationShare>>? _othersSub;
  List<LocationShare> _others = const [];
  Map<String, String> _names = const {};
  Timer? _expiryTimer;
  Timer? _contactsTimer;
  Offset? _dragPosition; // my own pin while I hold and drag it (map units)

  @override
  void initState() {
    super.initState();
    _othersSub = widget.services.locationShares.watchOthers().listen(
      (shares) {
        if (!mounted) return;
        final unknownPerson = shares.any((s) => !_names.containsKey(s.ownerId));
        setState(() => _others = shares);
        if (unknownPerson) _loadNames();
        _scheduleExpiry();
      },
      onError: (_) {}, // the map still works without live shares
    );
    _loadNames();
    // Removing a contact changes nothing in location_shares, so no live event
    // arrives. Re-checking who is still an accepted contact every 30 seconds
    // means a removed person's pin disappears within half a minute.
    _contactsTimer = Timer.periodic(const Duration(seconds: 30), (_) => _loadNames());
  }

  @override
  void dispose() {
    _contactsTimer?.cancel();
    _othersSub?.cancel();
    _expiryTimer?.cancel();
    _view.dispose();
    _query.dispose();
    super.dispose();
  }

  /// Names of people who share with me, from my accepted contacts.
  Future<void> _loadNames() async {
    try {
      final links = await widget.services.trustedContacts.list();
      if (!mounted) return;
      setState(() {
        _names = {
          for (final l in links)
            if (l.direction == ContactDirection.theyShareWithMe && l.accepted) l.personId: l.personName,
        };
      });
    } catch (_) {
      // Pins just say "Contact" until names load.
    }
  }

  /// Wakes up once, when the next share runs out, so its pin disappears on
  /// time. (The server also ends it, but that message can arrive late.)
  void _scheduleExpiry() {
    _expiryTimer?.cancel();
    final now = DateTime.now();
    final times = _others.where((s) => s.isActive(now)).map((s) => s.expiresAt).toList();
    if (times.isEmpty) return;
    final next = times.reduce((a, b) => a.isBefore(b) ? a : b);
    _expiryTimer = Timer(next.difference(now) + const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() {});
      _scheduleExpiry();
    });
  }

  void _reload() {
    setState(() {
      _places = widget.services.places.list();
      _reports = widget.services.reports.watch();
    });
  }

  void _resetView() {
    _view.value = Matrix4.identity();
    setState(() => _highlightId = null);
  }

  /// Zooms in on a building and rings it.
  void _focusPlace(Place place) {
    final canvas = canvasSizeFor(_viewport);
    final originX = (_viewport.width - canvas.width) / 2;
    final originY = (_viewport.height - canvas.height) / 2;
    final targetX = originX + place.x * canvas.width;
    final targetY = originY + place.y * canvas.height;
    // Put the place a bit above the middle so the search panel does not cover it.
    final dx = _viewport.width / 2 - _focusZoom * targetX;
    final dy = _viewport.height * 0.4 - _focusZoom * targetY;
    _view.value = Matrix4.translationValues(dx, dy, 0)
        .multiplied(Matrix4.diagonal3Values(_focusZoom, _focusZoom, 1));
    setState(() {
      _highlightId = place.id;
      _searchOpen = false;
      _query.clear();
    });
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent, // the aurora backdrop shows through
      // The map runs underneath the title, which floats on a small pane of glass.
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: GlassPanel(
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Text('Campus map', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        ),
      ),
      body: FutureBuilder<List<Place>>(
        future: _places,
        builder: (context, placesSnapshot) {
          if (placesSnapshot.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Could not load the campus map.'),
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
                  onPressed: _reload,
                  child: const Text('Try again'),
                ),
              ]),
            );
          }
          if (!placesSnapshot.hasData) return const Center(child: CircularProgressIndicator());
          final places = placesSnapshot.data!;

          return StreamBuilder<List<Report>>(
            stream: _reports,
            builder: (context, reportsSnapshot) {
              final reports = reportsSnapshot.data ?? const <Report>[];
              return _buildMap(context, places, reports, reportsFailed: reportsSnapshot.hasError);
            },
          );
        },
      ),
    );
  }

  Widget _buildMap(BuildContext context, List<Place> places, List<Report> reports, {required bool reportsFailed}) {
    final placeById = {for (final p in places) p.id: p};
    final security = _mode == MapMode.security;
    final pins = layoutPins(reports, placeById, includeResolved: security);

    // The most urgent open status per building (for the Security glow).
    final busy = <String, ReportStatus>{};
    for (final r in reports) {
      if (r.status == ReportStatus.resolved) continue;
      final current = busy[r.placeId];
      if (current == null || r.status.index < current.index) busy[r.placeId] = r.status;
    }

    return ListenableBuilder(
      listenable: widget.services.sharing,
      builder: (context, _) => _buildCanvas(context, places, reports, pins, busy, security, placeById, reportsFailed),
    );
  }

  Widget _buildCanvas(
    BuildContext context,
    List<Place> places,
    List<Report> reports,
    List<MapPin> pins,
    Map<String, ReportStatus> busy,
    bool security,
    Map<String, Place> placeById,
    bool reportsFailed,
  ) {
    final mine = widget.services.sharing.current;
    final now = DateTime.now();
    // Only people who are STILL accepted contacts are drawn (_names holds just those).
    final others = _others.where((s) => s.isActive(now) && _names.containsKey(s.ownerId)).toList();

    return LayoutBuilder(builder: (context, constraints) {
      _viewport = constraints.biggest;
      final canvas = canvasSizeFor(_viewport);

      return Stack(
        children: [
          InteractiveViewer(
            transformationController: _view,
            minScale: 1,
            maxScale: 5,
            boundaryMargin: const EdgeInsets.all(120),
            child: Container(
              width: _viewport.width,
              height: _viewport.height,
              color: MapColors.outside, // grass beyond the campus wall: no empty bands
              child: Center(
                child: SizedBox(
                  width: canvas.width,
                  height: canvas.height,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    // Tapping a building shows what is known about it.
                    onTapUp: (details) {
                      final unit = Offset(
                        details.localPosition.dx / canvas.width,
                        details.localPosition.dy / canvas.height,
                      );
                      final building = buildingAt(unit, places);
                      if (mine != null && mine.mode == ShareMode.demo) {
                        // Demo sharing: a tap places my pin (snapping to a building's centre).
                        final spot = building != null
                            ? Offset(building.x, building.y)
                            : Offset(unit.dx.clamp(0.02, 0.98), unit.dy.clamp(0.02, 0.98));
                        widget.services.sharing.moveTo(spot.dx, spot.dy);
                        return;
                      }
                      if (building != null) _showPlaceSheet(building, reports);
                    },
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // The still drawing sits in its own layer, so it is drawn once and the
                        // moving scenery on top can repaint every frame without redrawing it.
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              key: const Key('campus-canvas'),
                              painter: CampusPainter(
                                places: places,
                                securityMode: security,
                                busyPlaces: busy,
                                highlightId: _highlightId,
                              ),
                            ),
                          ),
                        ),
                        // Swaying trees, drifting clouds, water, lamp light. Never takes taps.
                        Positioned.fill(
                          child: IgnorePointer(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: CampusAmbientPainter(clock: AmbientClock.of(context), places: places),
                              ),
                            ),
                          ),
                        ),
                        if (security)
                          for (final spot in places.where((p) => !p.isBuilding))
                            _positioned(canvas, Offset(spot.x, spot.y), _SafetySpotMarker(
                              key: Key('spot-${spot.id}'),
                              place: spot,
                              onTap: () => _showSpotSheet(spot),
                            )),
                        for (final pin in pins)
                          _positioned(canvas, pin.position, _PinMarker(
                            key: Key(pin.isOverflow ? 'pin-more-${pin.place.id}' : 'pin-${pin.report!.id}'),
                            pin: pin,
                            security: security,
                            onTap: () => pin.isOverflow
                                ? _showPlaceSheet(pin.place, reports)
                                : _showReportSheet(pin.report!, pin.place),
                          )),
                        for (final share in others)
                          _positionedPerson(canvas, Offset(share.x, share.y), _PersonMarker(
                            key: Key('person-${share.ownerId}'),
                            label: _names[share.ownerId] ?? 'Contact',
                            demo: share.mode == ShareMode.demo,
                          )),
                        if (mine != null)
                          _positionedPerson(canvas, _dragPosition ?? Offset(mine.x, mine.y), GestureDetector(
                            key: const Key('my-pin'),
                            // Hold, then drag (a plain drag would pan the map). Demo mode only.
                            onLongPressMoveUpdate: mine.mode != ShareMode.demo
                                ? null
                                : (d) => setState(() {
                                      final start = Offset(mine.x, mine.y);
                                      _dragPosition = Offset(
                                        (start.dx + d.localOffsetFromOrigin.dx / canvas.width).clamp(0.02, 0.98),
                                        (start.dy + d.localOffsetFromOrigin.dy / canvas.height).clamp(0.02, 0.98),
                                      );
                                    }),
                            onLongPressEnd: mine.mode != ShareMode.demo
                                ? null
                                : (_) {
                                    final spot = _dragPosition;
                                    setState(() => _dragPosition = null);
                                    if (spot != null) widget.services.sharing.moveTo(spot.dx, spot.dy);
                                  },
                            child: _PersonMarker(label: 'You', demo: mine.mode == ShareMode.demo, isMe: true),
                          )),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (reportsFailed)
            const Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.all(8),
                child: Chip(label: Text('Could not load reports')),
              ),
            ),
          // Everything that floats at the top, in one tidy column.
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              // Start below the floating title (the map runs under it).
              padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _modeSelector(),
                  Padding(padding: const EdgeInsets.only(top: 6), child: _statsPill(reports)),
                  if (_highlightId != null && placeById[_highlightId] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: InputChip(
                        avatar: const Icon(Icons.place, size: 18),
                        label: Text(placeById[_highlightId]!.name),
                        onDeleted: _resetView,
                        deleteButtonTooltipMessage: 'Clear and reset the view',
                      ),
                    ),
                  if (mine != null && mine.mode == ShareMode.demo)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Chip(
                        avatar: Icon(Icons.touch_app_outlined, size: 18),
                        label: Text('DEMO: tap the map to move your pin'),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Align(alignment: Alignment.bottomCenter, child: _searchPanel(places)),
        ],
      );
    });
  }

  Widget _positionedPerson(Size canvas, Offset unit, Widget child) => Positioned(
        left: unit.dx * canvas.width - 50,
        top: unit.dy * canvas.height - _pinSize / 2,
        width: 100,
        height: _pinSize + 22,
        child: child,
      );

  Widget _positioned(Size canvas, Offset unit, Widget child) => Positioned(
        left: unit.dx * canvas.width - _pinSize / 2,
        top: unit.dy * canvas.height - _pinSize / 2,
        width: _pinSize,
        height: _pinSize,
        child: child,
      );

  // ------------------------------------------------------------ controls

  Widget _modeSelector() {
    Widget button(MapMode mode, IconData icon, String label) {
      final selected = _mode == mode;
      return Tooltip(
        message: '$label mode',
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => setState(() => _mode = mode),
          child: SizedBox(
            height: 38,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 18, color: selected ? AppColors.teal : Colors.white70),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: selected ? AppColors.teal : Colors.white70)),
              ]),
            ),
          ),
        ),
      );
    }

    return GlassPanel(
      radius: 26,
      liquid: true,
      padding: const EdgeInsets.all(4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        // IntrinsicWidth makes both buttons as wide as the wider one, so the
        // sliding pill (exactly half the width) always lines up with its button.
        IntrinsicWidth(
          child: Stack(children: [
            Positioned.fill(
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                alignment: _mode == MapMode.normal ? Alignment.centerLeft : Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.teal.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.teal.withValues(alpha: 0.8)),
                      boxShadow: [BoxShadow(color: AppColors.teal.withValues(alpha: 0.35), blurRadius: 14, spreadRadius: -2)],
                    ),
                  ),
                ),
              ),
            ),
            Row(children: [
              Expanded(child: button(MapMode.normal, Icons.map_outlined, 'Normal')),
              Expanded(child: button(MapMode.security, Icons.shield_outlined, 'Security')),
            ]),
          ]),
        ),
        IconButton(
          tooltip: 'Reset view',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.center_focus_strong_outlined),
          onPressed: _resetView,
        ),
      ]),
    );
  }

  /// A small glass pill with how many reports are open. The numbers roll when they change.
  Widget _statsPill(List<Report> reports) {
    final fresh = reports.where((r) => r.status == ReportStatus.newReport).length;
    final inProgress = reports.where((r) => r.status == ReportStatus.inProgress).length;
    Widget part(Color color, int count, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle, boxShadow: [BoxShadow(color: color.withValues(alpha: 0.8), blurRadius: 6)]),
          ),
          const SizedBox(width: 6),
          RollingNumber('$count', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          Text(' $label', style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ]);
    return GlassPanel(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        part(AppColors.statusNew, fresh, 'new'),
        const SizedBox(width: 14),
        part(AppColors.statusInProgress, inProgress, 'in progress'),
      ]),
    );
  }

  Widget _searchPanel(List<Place> places) {
    final text = _query.text.trim().toLowerCase();
    final matches = places.where((p) => text.isEmpty || p.name.toLowerCase().contains(text)).take(5).toList();

    return Padding(
      // Sits above the floating navigation bar.
      padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + MediaQuery.paddingOf(context).bottom),
      child: GlassPanel(
        radius: 24,
        liquid: true,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.bottomCenter,
          child: !_searchOpen
              ? ListTile(
                  key: const Key('search-collapsed'),
                  leading: const Icon(Icons.search),
                  title: const Text('Search campus'),
                  onTap: () => setState(() => _searchOpen = true),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final place in matches)
                      ListTile(
                        key: Key('result-${place.id}'),
                        dense: true,
                        leading: Icon(place.isBuilding ? Icons.apartment : Icons.local_police_outlined),
                        title: Text(place.name),
                        subtitle: place.isBuilding ? null : const Text('Safety spot'),
                        onTap: () => _focusPlace(place),
                      ),
                    if (matches.isEmpty)
                      const ListTile(dense: true, title: Text('Nothing found')),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 4, 4),
                      child: TextField(
                        controller: _query,
                        autofocus: true,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search campus',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: IconButton(
                            tooltip: 'Close search',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() {
                              _searchOpen = false;
                              _query.clear();
                            }),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------- sheets

  void _showReportSheet(Report report, Place place) {
    showGlassSheet<void>(
      context,
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(report.category.icon),
            const SizedBox(width: 8),
            Expanded(child: Text(report.category.label, style: Theme.of(context).textTheme.titleLarge)),
          ]),
          const SizedBox(height: 12),
          _StatusChip(report.status),
          const SizedBox(height: 8),
          Text('Where: ${place.name}'),
          Text('Sent: ${formatDateTime(report.createdAt)}'),
        ],
      ),
    );
  }

  void _showSpotSheet(Place spot) {
    showGlassSheet<void>(
      context,
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(_spotIcon(spot), color: AppColors.teal),
            const SizedBox(width: 8),
            Expanded(child: Text(spot.name, style: Theme.of(context).textTheme.titleLarge)),
          ]),
          if (spot.description.isNotEmpty) ...[const SizedBox(height: 8), Text(spot.description)],
        ],
      ),
    );
  }

  void _showPlaceSheet(Place place, List<Report> allReports) {
    final here = allReports.where((r) => r.placeId == place.id && r.status != ReportStatus.resolved).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    showGlassSheet<void>(
      context,
      scrollable: true,
      builder: (_) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.5),
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(place.name, style: Theme.of(context).textTheme.titleLarge),
            if (place.description.isNotEmpty) ...[const SizedBox(height: 4), Text(place.description)],
            const SizedBox(height: 16),
            Text(here.isEmpty ? 'No open reports here.' : '${here.length} open report${here.length == 1 ? '' : 's'}',
                style: Theme.of(context).textTheme.titleSmall),
            for (final r in here)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(r.category.icon),
                title: Text(r.category.label),
                subtitle: Text(timeAgo(r.createdAt)),
                trailing: _StatusChip(r.status),
              ),
          ],
        ),
      ),
    );
  }
}

IconData _spotIcon(Place spot) =>
    spot.name.toLowerCase().contains('blue light') ? Icons.phone_in_talk : Icons.local_police_outlined;

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);
  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.forStatus(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Text(status.label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}

class _PinMarker extends StatelessWidget {
  const _PinMarker({super.key, required this.pin, required this.security, required this.onTap});
  final MapPin pin;
  final bool security;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final report = pin.report;
    final color = report == null ? AppColors.amber : AppColors.forStatus(report.status);
    final resolved = report?.status == ReportStatus.resolved;
    final isNew = report?.status == ReportStatus.newReport;
    Widget marker = GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: resolved ? 0.55 : 1,
        child: Container(
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: [
              const BoxShadow(color: Color(0x80000000), blurRadius: 5, offset: Offset(0, 2)),
              if (security && !resolved) BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 12, spreadRadius: 3),
            ],
          ),
          child: Center(
            child: report == null
                ? Text('+${pin.overflow}', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 11))
                : Icon(report.category.icon, size: 16, color: Colors.black87),
          ),
        ),
      ),
    );
    // New reports send out a slow ring, so they catch the eye.
    if (isNew) {
      marker = Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: IgnorePointer(child: _PulseRing(color: color))),
        marker,
      ]);
    }
    // Pins pop onto the map when they first appear.
    if (motionOn(context)) {
      marker = marker
          .animate()
          .scale(begin: const Offset(0.2, 0.2), end: const Offset(1, 1), duration: 480.ms, curve: Curves.easeOutBack)
          .fadeIn(duration: 220.ms);
    }
    return marker;
  }
}

/// A ring that swells out from a pin and fades, again and again.
class _PulseRing extends StatelessWidget {
  const _PulseRing({required this.color, this.speed = 16, this.rings = 1});
  final Color color;
  final int speed; // pulses per turn of the shared clock (16 = one every 3 seconds)
  final int rings;

  @override
  Widget build(BuildContext context) {
    final clock = AmbientClock.of(context);
    return AnimatedBuilder(
      animation: clock,
      builder: (context, _) => CustomPaint(painter: _PulseRingPainter(color, (clock.value * speed) % 1, rings)),
    );
  }
}

class _PulseRingPainter extends CustomPainter {
  _PulseRingPainter(this.color, this.phase, this.rings);
  final Color color;
  final double phase;
  final int rings;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < rings; i++) {
      final p = (phase + i / rings) % 1;
      canvas.drawCircle(
        size.center(Offset.zero),
        size.width / 2 * (1 + 0.9 * p),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: 0.55 * (1 - p)),
      );
    }
  }

  @override
  bool shouldRepaint(_PulseRingPainter old) => old.phase != phase || old.color != color;
}

class _SafetySpotMarker extends StatelessWidget {
  const _SafetySpotMarker({super.key, required this.place, required this.onTap});
  final Place place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0B2E2B),
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.teal, width: 2),
          boxShadow: [BoxShadow(color: AppColors.teal.withValues(alpha: 0.5), blurRadius: 10, spreadRadius: 2)],
        ),
        child: Center(child: Icon(_spotIcon(place), size: 16, color: AppColors.teal)),
      ),
    );
  }
}

const _personColor = Color(0xFF8B5CF6); // purple: different from report colors and safety teal

/// A person sharing their location: a purple dot with their name underneath.
class _PersonMarker extends StatelessWidget {
  const _PersonMarker({super.key, required this.label, required this.demo, this.isMe = false});
  final String label;
  final bool demo;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: _pinSize,
          height: _pinSize,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Radar rings: this person is live on the map.
              Positioned.fill(child: IgnorePointer(child: _PulseRing(color: isMe ? AppColors.teal : _personColor, speed: 12, rings: 2))),
              Container(
                decoration: BoxDecoration(
                  color: isMe ? AppColors.teal : _personColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: [BoxShadow(color: _personColor.withValues(alpha: 0.6), blurRadius: 10, spreadRadius: 2)],
                ),
                child: const Center(child: Icon(Icons.person, size: 18, color: Colors.white)),
              ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(8)),
          child: Text(
            demo ? '$label (DEMO)' : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
