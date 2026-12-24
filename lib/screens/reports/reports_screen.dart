import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/app_services.dart';
import '../../theme.dart';
import 'submit_report_screen.dart';

/// Screen 3: three columns (New, In Progress, Resolved).
/// Students only ever see category, building and status here. The private
/// details are protected by the database, not just hidden by this screen.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late Stream<List<Report>> _reports = widget.services.reports.watch();
  late Future<List<Place>> _places = widget.services.places.list();

  void _reload() {
    setState(() {
      _reports = widget.services.reports.watch();
      _places = widget.services.places.list();
    });
  }

  Future<void> _openForm() async {
    final sent = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SubmitReportScreen(services: widget.services, places: _places),
      ),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report sent. Thank you for helping keep campus safe.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.add),
        label: const Text('Submit a report'),
      ),
      body: FutureBuilder<List<Place>>(
        future: _places,
        builder: (context, placesSnapshot) {
          // If places fail to load we still show reports, with a generic building name.
          final names = {
            for (final p in placesSnapshot.data ?? const <Place>[]) p.id: p.name,
          };
          return StreamBuilder<List<Report>>(
            stream: _reports,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Could not load reports.'),
                      const SizedBox(height: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
                        onPressed: _reload,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return _Board(reports: snapshot.data!, placeNames: names);
            },
          );
        },
      ),
    );
  }
}

class _Board extends StatelessWidget {
  const _Board({required this.reports, required this.placeNames});
  final List<Report> reports;
  final Map<String, String> placeNames;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Extra room at the bottom so the floating button never covers a card.
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final status in ReportStatus.values)
            Expanded(
              child: _StatusColumn(
                status: status,
                reports: reports.where((r) => r.status == status).toList(),
                placeNames: placeNames,
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusColumn extends StatelessWidget {
  const _StatusColumn({required this.status, required this.reports, required this.placeNames});
  final ReportStatus status;
  final List<Report> reports;
  final Map<String, String> placeNames;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.forStatus(status);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
              border: Border(bottom: BorderSide(color: color, width: 3)),
            ),
            child: Column(
              children: [
                Text(status.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                Text('${reports.length}', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: reports.isEmpty
                ? const Center(child: Text('None', style: TextStyle(color: Colors.white54)))
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: reports.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, i) => _ReportCard(
                      report: reports[i],
                      placeName: placeNames[reports[i].placeId] ?? 'Campus',
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.placeName});
  final Report report;
  final String placeName;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showSheet(context),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(report.category.icon, size: 18, color: AppColors.forStatus(report.status)),
              const SizedBox(height: 4),
              Text(report.category.label,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text(placeName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 2),
              Text(timeAgo(report.createdAt), style: const TextStyle(fontSize: 11, color: Colors.white54)),
            ],
          ),
        ),
      ),
    );
  }

  void _showSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(report.category.icon),
                const SizedBox(width: 8),
                Expanded(child: Text(report.category.label, style: Theme.of(context).textTheme.titleLarge)),
              ]),
              const SizedBox(height: 12),
              Text('Where: $placeName'),
              Text('Status: ${report.status.label}'),
              Text('Sent: ${formatDateTime(report.createdAt)}'),
            ],
          ),
        ),
      ),
    );
  }
}
