import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/app_services.dart';
import '../../theme.dart';
import 'staff_report_detail.dart';

/// The admin panel (build step 7): what campus safety staff see in place of the
/// student Security screen. Every report in full, grouped by status.
///
/// This screen is only SHOWN to staff, but the real protection is in the
/// database: a student calling the same queries gets no details back, and
/// cannot change a status.
class StaffBoard extends StatefulWidget {
  const StaffBoard({super.key, required this.services});
  final AppServices services;

  @override
  State<StaffBoard> createState() => _StaffBoardState();
}

class _StaffBoardState extends State<StaffBoard> {
  late Future<List<Place>> _places = widget.services.places.list();
  List<Report>? _reports; // null until the first list arrives
  bool _reportsFailed = false;
  Map<String, ReportDetails> _details = const {};
  String? _detailsError;
  StreamSubscription<List<Report>>? _sub;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  /// ONE subscription to the live report list. Whenever it changes we also
  /// fetch the private details again (staff only).
  void _listen() {
    _sub?.cancel();
    _sub = widget.services.reports.watch().listen((reports) {
      if (!mounted) return;
      setState(() {
        _reports = reports;
        _reportsFailed = false;
      });
      _loadDetails();
    }, onError: (_) {
      if (mounted) setState(() => _reportsFailed = true);
    });
  }

  Future<void> _loadDetails() async {
    try {
      final details = await widget.services.staffReports.loadAllDetails();
      if (!mounted) return;
      setState(() {
        _details = details;
        _detailsError = null;
      });
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _detailsError = e.message);
    }
  }

  void _retry() {
    setState(() {
      _reportsFailed = false;
      _places = widget.services.places.list();
    });
    _listen();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reportsFailed) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Could not load reports.'),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
            onPressed: _retry,
            child: const Text('Try again'),
          ),
        ]),
      );
    }
    final reports = _reports;
    if (reports == null) return const Center(child: CircularProgressIndicator());

    return FutureBuilder<List<Place>>(
      future: _places,
      builder: (context, placesSnapshot) {
        final names = {for (final p in placesSnapshot.data ?? const <Place>[]) p.id: p.name};
        return DefaultTabController(
          length: ReportStatus.values.length,
          child: Column(
            children: [
              TabBar(
                tabs: [
                  for (final s in ReportStatus.values)
                    Tab(text: '${s.label} (${reports.where((r) => r.status == s).length})'),
                ],
              ),
              if (_detailsError != null)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.error_outline),
                  title: Text(_detailsError!),
                  trailing: TextButton(onPressed: _loadDetails, child: const Text('Retry')),
                ),
              Expanded(
                child: TabBarView(
                  children: [
                    for (final s in ReportStatus.values)
                      _StatusList(
                        status: s,
                        reports: reports.where((r) => r.status == s).toList(),
                        details: _details,
                        placeNames: names,
                        services: widget.services,
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatusList extends StatelessWidget {
  const _StatusList({
    required this.status,
    required this.reports,
    required this.details,
    required this.placeNames,
    required this.services,
  });

  final ReportStatus status;
  final List<Report> reports;
  final Map<String, ReportDetails> details;
  final Map<String, String> placeNames;
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    if (reports.isEmpty) {
      return Center(child: Text('No ${status.label.toLowerCase()} reports.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: reports.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final report = reports[i];
        final detail = details[report.id];
        final place = placeNames[report.placeId] ?? 'Campus';
        return Card(
          key: Key('staff-card-${report.id}'),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => StaffReportDetailScreen(
                  services: services,
                  report: report,
                  placeName: place,
                  details: detail,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(report.category.icon, color: AppColors.forStatus(report.status)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(report.category.label, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    Text(timeAgo(report.createdAt), style: const TextStyle(fontSize: 12, color: Colors.white54)),
                  ]),
                  const SizedBox(height: 4),
                  Text(place),
                  const SizedBox(height: 4),
                  Text(
                    detail == null ? 'Loading details...' : detail.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (detail != null) ...[
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.person_outline, size: 14, color: Colors.white54),
                      const SizedBox(width: 4),
                      Text('From ${detail.reporterName}', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                      if (detail.photoPath != null) ...[
                        const SizedBox(width: 12),
                        const Icon(Icons.photo_outlined, size: 14, color: Colors.white54),
                        const Text(' photo', style: TextStyle(fontSize: 12, color: Colors.white70)),
                      ],
                    ]),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
