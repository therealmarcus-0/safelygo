import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/app_services.dart';
import '../../widgets/common.dart';
import '../../widgets/glass/glass.dart';

/// Trusted contacts: ask someone by email, accept or decline requests sent to
/// you, and remove people. Nobody sees your location until they accept.
class TrustedContactsCard extends StatefulWidget {
  const TrustedContactsCard({super.key, required this.services, required this.refresh});
  final AppServices services;

  /// Bumped by the Security screen (pull to refresh) to reload this card.
  final ValueNotifier<int> refresh;

  @override
  State<TrustedContactsCard> createState() => _TrustedContactsCardState();
}

class _TrustedContactsCardState extends State<TrustedContactsCard> {
  final _email = TextEditingController();
  late Future<List<ContactLink>> _links = widget.services.trustedContacts.list();
  bool _busy = false;
  String? _message;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_reload);
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_reload);
    _email.dispose();
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _links = widget.services.trustedContacts.list();
    });
  }

  /// Runs a button action with a spinner lock and a shared error message.
  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    _reload();
  }

  Future<void> _sendRequest() async {
    final problem = validateEmail(_email.text);
    if (problem != null) {
      setState(() {
        _error = problem;
        _message = null;
      });
      return;
    }
    await _run(() async {
      final reply = await widget.services.trustedContacts.request(_email.text.trim());
      if (mounted) {
        setState(() {
          _message = reply; // the same text whether or not the email has an account
          _email.clear();
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FutureBuilder<List<ContactLink>>(
          future: _links,
          builder: (context, snapshot) {
            final links = snapshot.data ?? const <ContactLink>[];
            final requests = links.where((l) => l.isIncomingRequest).toList();
            final iShareWith = links.where((l) => l.direction == ContactDirection.iShareWithThem && l.accepted).toList();
            final shareWithMe = links.where((l) => l.direction == ContactDirection.theyShareWithMe && l.accepted).toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(icon: Icons.group_outlined, title: 'Trusted contacts'),
                const SizedBox(height: 4),
                const Text(
                  'Add people you trust. They only see your location while you are sharing, '
                  'and only after they accept.',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('contact-email'),
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        onSubmitted: (_) => _sendRequest(),
                        decoration: const InputDecoration(labelText: 'Their student email'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 56,
                      child: FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(80, 56)),
                        onPressed: _busy ? null : _sendRequest,
                        child: const Text('Add'),
                      ),
                    ),
                  ],
                ),
                if (_message != null) ...[const SizedBox(height: 8), Text(_message!)],
                if (_error != null) ...[const SizedBox(height: 8), ErrorBanner(_error!)],
                if (snapshot.hasError) ...[
                  const SizedBox(height: 8),
                  ErrorBanner('Could not load your trusted contacts.'),
                  TextButton(onPressed: _reload, child: const Text('Try again')),
                ],
                if (requests.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('Requests for you', style: Theme.of(context).textTheme.titleSmall),
                  for (final r in requests)
                    ListTile(
                      key: Key('request-${r.id}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(r.personName),
                      subtitle: const Text('wants to share their location with you'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        TextButton(
                          onPressed: _busy ? null : () => _run(() => widget.services.trustedContacts.remove(r.id)),
                          child: const Text('Decline'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
                          onPressed: _busy ? null : () => _run(() => widget.services.trustedContacts.accept(r.id)),
                          child: const Text('Accept'),
                        ),
                      ]),
                    ),
                ],
                _section(context, 'People who can see me when I share', iShareWith),
                _section(context, 'People sharing with me', shareWithMe),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String title, List<ContactLink> people) {
    if (people.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        for (final p in people)
          ListTile(
            key: Key('person-${p.id}'),
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
            title: Text(p.personName),
            trailing: IconButton(
              tooltip: 'Remove ${p.personName}',
              icon: const Icon(Icons.person_remove_outlined),
              onPressed: _busy ? null : () => _run(() => widget.services.trustedContacts.remove(p.id)),
            ),
          ),
      ],
    );
  }
}
