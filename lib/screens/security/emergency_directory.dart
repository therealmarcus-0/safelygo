import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../services/app_services.dart';
import '../../widgets/common.dart';
import '../../widgets/glass/glass.dart';

/// The big call button plus the full directory. All numbers are fake demo
/// numbers; the dialer opens with the number typed in, and the person still
/// has to press call.
class EmergencyDirectory extends StatefulWidget {
  const EmergencyDirectory({super.key, required this.services});
  final AppServices services;

  @override
  State<EmergencyDirectory> createState() => _EmergencyDirectoryState();
}

class _EmergencyDirectoryState extends State<EmergencyDirectory> {
  late Future<List<EmergencyContact>> _contacts = widget.services.emergencyContacts.list();

  void _retry() => setState(() {
      _contacts = widget.services.emergencyContacts.list();
    });

  Future<void> _call(EmergencyContact contact) async {
    final opened = await widget.services.callNumber(contact.phone);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the phone app for that number.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<EmergencyContact>>(
      future: _contacts,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: const Text('Could not load the emergency contacts'),
              trailing: TextButton(onPressed: _retry, child: const Text('Retry')),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
        }
        final contacts = snapshot.data!;
        if (contacts.isEmpty) {
          return const Card(child: ListTile(title: Text('No emergency contacts have been added yet.')));
        }
        final first = contacts.first;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The most urgent number first, as one big button.
            // A soft red glow slowly swells around it, so it is easy to find in a hurry.
            Pressable(
              child: PulseGlow(
                color: const Color(0xFFDC2626),
                radius: 14,
                child: FilledButton.icon(
                  key: const Key('call-first'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(64),
                  ),
                  icon: const Icon(Icons.call),
                  label: Text('Call ${first.name}'),
                  onPressed: () => _call(first),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Demo app: these numbers are fake and do not reach real help. '
              'In a real emergency, use your real local emergency number.',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 16),
            const SectionHeader(icon: Icons.contact_phone_outlined, title: 'Emergency contacts'),
            const SizedBox(height: 10),
            GlassCard(
              child: Column(
                children: [
                  for (final contact in contacts)
                    ListTile(
                      key: Key('contact-${contact.id}'),
                      title: Text(contact.name),
                      subtitle: Text('${contact.description}\n${contact.phone}'),
                      isThreeLine: contact.description.isNotEmpty,
                      trailing: IconButton.filledTonal(
                        tooltip: 'Call ${contact.name}',
                        icon: const Icon(Icons.call),
                        onPressed: () => _call(contact),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
