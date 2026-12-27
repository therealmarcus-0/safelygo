import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../../widgets/glass/glass.dart';

/// Account recovery, last step: choose a new password. Shown by the AuthGate
/// right after a correct reset code.
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({
    super.key,
    required this.auth,
    required this.onDone,
  });
  final AuthService auth;

  /// Called after the password was changed; the gate then shows the app.
  final VoidCallback onDone;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.setNewPassword(_password.text);
      widget.onDone();
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(
        title: const Text('Choose a new password'),
        automaticallyImplyLeading: false,
        actions: [
          // Backing out signs the half-finished session out again.
          TextButton(
            onPressed: _busy ? null : widget.auth.signOut,
            child: const Text('Cancel'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: GlassPanel(
                radius: 28,
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PasswordField(
                        controller: _password,
                        label: 'New password (8+ characters)',
                        validator: validatePassword,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 12),
                      PasswordField(
                        controller: _confirm,
                        label: 'Confirm new password',
                        validator: (v) => v != _password.text
                            ? 'The passwords do not match'
                            : null,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _save(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        ErrorBanner(_error!),
                      ],
                      const SizedBox(height: 16),
                      BusyButton(
                        label: 'Save password',
                        busy: _busy,
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
