import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../data/photo_picker.dart';
import '../../helpers.dart';
import '../../services/app_services.dart';
import '../../widgets/common.dart';
import '../../widgets/glass/glass.dart';

/// The "new report" form: category, building, description, when it happened,
/// and an optional photo.
class SubmitReportScreen extends StatefulWidget {
  const SubmitReportScreen({super.key, required this.services, required this.places});
  final AppServices services;
  final Future<List<Place>> places;

  @override
  State<SubmitReportScreen> createState() => _SubmitReportScreenState();
}

class _SubmitReportScreenState extends State<SubmitReportScreen> {
  static const maxDescription = 500;

  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  ReportCategory? _category;
  String? _placeId;
  DateTime? _occurredAt; // null means "now"
  PickedPhoto? _photo;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _choosePhoto(PhotoSource source) async {
    try {
      final photo = await widget.services.pickPhoto(source);
      if (photo != null && mounted) setState(() => _photo = photo);
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open the photo. Please try again.');
    }
  }

  Future<void> _chooseTime() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _occurredAt ?? now,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt ?? now),
    );
    if (time == null) return;
    var picked = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (picked.isAfter(now)) picked = now; // the database refuses the future
    setState(() => _occurredAt = picked);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.services.reports.submit(NewReport(
        id: newUuid(),
        category: _category!,
        placeId: _placeId!,
        description: _description.text.trim(),
        occurredAt: _occurredAt,
        photo: _photo,
      ));
      if (mounted) Navigator.pop(context, true);
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(title: const Text('Submit a report')),
      body: SafeArea(
        child: FutureBuilder<List<Place>>(
          future: widget.places,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('Could not load the buildings. Go back and try again.'));
            }
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final buildings = snapshot.data!.where((p) => p.isBuilding).toList();
            return _buildForm(context, buildings);
          },
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, List<Place> buildings) {
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<ReportCategory>(
            isExpanded: true, // lets long names shrink instead of overflowing
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'What happened?'),
            items: [
              for (final c in ReportCategory.values)
                DropdownMenuItem(
                  value: c,
                  child: Row(children: [
                    Icon(c.icon, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: Text(c.label, overflow: TextOverflow.ellipsis)),
                  ]),
                ),
            ],
            validator: (v) => v == null ? 'Pick a category' : null,
            onChanged: (v) => setState(() => _category = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _placeId,
            decoration: const InputDecoration(labelText: 'Where?'),
            items: [for (final p in buildings) DropdownMenuItem(value: p.id, child: Text(p.name))],
            validator: (v) => v == null ? 'Pick a building' : null,
            onChanged: (v) => setState(() => _placeId = v),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _description,
            maxLength: maxDescription,
            maxLines: 5,
            minLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'What did you see?', alignLabelWithHint: true),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Describe what happened' : null,
          ),
          const SizedBox(height: 8),
          GlassCard(
            radius: 14,
            child: ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('When did it happen?'),
              subtitle: Text(_occurredAt == null ? 'Just now' : formatDateTime(_occurredAt!)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_occurredAt != null)
                  IconButton(
                    tooltip: 'Use the current time',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _occurredAt = null),
                  ),
                TextButton(onPressed: _chooseTime, child: const Text('Change')),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          _photoSection(),
          const SizedBox(height: 12),
          FauxGlass(
            radius: 14,
            padding: const EdgeInsets.all(12),
            child: const Row(children: [
              Icon(Icons.lock_outline, size: 18, color: Color(0xFF14B8A6)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Other students only see the category, building and status. '
                  'They never see your name or what you wrote.',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
            ]),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            ErrorBanner(_error!),
          ],
          const SizedBox(height: 16),
          BusyButton(label: 'Send report', busy: _busy, onPressed: _submit),
        ],
      ),
    );
  }

  Widget _photoSection() {
    if (_photo != null) {
      return Card(
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Image.memory(_photo!.bytes, height: 180, width: double.infinity, fit: BoxFit.cover),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton.filled(
                tooltip: 'Remove photo',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _photo = null),
              ),
            ),
          ],
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Take photo'),
            onPressed: () => _choosePhoto(PhotoSource.camera),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Choose photo'),
            onPressed: () => _choosePhoto(PhotoSource.gallery),
          ),
        ),
      ],
    );
  }
}
