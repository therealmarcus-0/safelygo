import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/app_services.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/glass/glass.dart';

/// One report in full, with the status controls (New -> In Progress -> Resolved).
class StaffReportDetailScreen extends StatefulWidget {
  const StaffReportDetailScreen({
    super.key,
    required this.services,
    required this.report,
    required this.placeName,
    required this.details,
  });

  final AppServices services;
  final Report report;
  final String placeName;
  final ReportDetails? details; // null if the details have not loaded

  @override
  State<StaffReportDetailScreen> createState() => _StaffReportDetailScreenState();
}

class _StaffReportDetailScreenState extends State<StaffReportDetailScreen> {
  late ReportStatus _status = widget.report.status;
  bool _busy = false;
  String? _error;
  Future<Uint8List?>? _photo;

  @override
  void initState() {
    super.initState();
    final path = widget.details?.photoPath;
    if (path != null) _photo = widget.services.staffReports.downloadPhoto(path);
  }

  Future<void> _changeStatus(ReportStatus next) async {
    if (next == _status || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.services.staffReports.setStatus(widget.report.id, next);
      if (mounted) setState(() => _status = next);
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final details = widget.details;
    return GlassScaffold(
      appBar: AppBar(title: Text(report.category.label)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            Icon(report.category.icon, color: AppColors.forStatus(_status)),
            const SizedBox(width: 8),
            Expanded(child: Text(widget.placeName, style: Theme.of(context).textTheme.titleLarge)),
          ]),
          const SizedBox(height: 16),
          Text('Status', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<ReportStatus>(
            // The selected segment takes the color of the status it stands for.
            style: SegmentedButton.styleFrom(
              backgroundColor: const Color(0x4D182B48),
              selectedBackgroundColor: AppColors.forStatus(_status).withValues(alpha: 0.32),
              selectedForegroundColor: Colors.white,
              side: BorderSide(color: AppColors.forStatus(_status).withValues(alpha: 0.6)),
            ),
            segments: [
              for (final s in ReportStatus.values)
                ButtonSegment(value: s, label: Text(s.label, style: const TextStyle(fontSize: 12))),
            ],
            selected: {_status},
            showSelectedIcon: false,
            onSelectionChanged: _busy ? null : (s) => _changeStatus(s.first),
          ),
          if (_error != null) ...[const SizedBox(height: 8), ErrorBanner(_error!)],
          const SizedBox(height: 20),
          if (details == null)
            const Text('The details have not loaded yet. Go back and open this report again.')
          else ...[
            GlassPanel(
              radius: 18,
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                _row('Sent by', details.reporterName),
                _row('Happened', formatDateTime(details.occurredAt)),
                _row('Reported', formatDateTime(report.createdAt)),
              ]),
            ),
            const SizedBox(height: 12),
            Text('What they wrote', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Card(child: Padding(padding: const EdgeInsets.all(12), child: Text(details.description))),
            if (_photo != null) ...[
              const SizedBox(height: 16),
              Text('Photo', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              FutureBuilder<Uint8List?>(
                future: _photo,
                builder: (context, snapshot) {
                  if (snapshot.hasError) return const Text('Could not load the photo.');
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
                  }
                  final bytes = snapshot.data;
                  if (bytes == null) return const Text('The photo is missing.');
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(bytes, key: const Key('report-photo'), fit: BoxFit.contain),
                  );
                },
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 90, child: Text(label, style: const TextStyle(color: Colors.white60))),
          Expanded(child: Text(value)),
        ]),
      );
}
