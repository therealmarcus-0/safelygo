import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import 'enter_code_screen.dart';
import '../../widgets/glass/glass.dart';

/// Account recovery, step 1: ask for the email, then email a 6-digit code.
/// The next screen is shown whether or not the email has an account, so nobody
/// can use this screen to find out who is signed up.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, required this.auth});
  final AuthService auth;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.sendRecoveryCode(_email.text);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => EnterCodeScreen(
            auth: widget.auth,
            email: _email.text.trim(),
            kind: CodeKind.recovery,
          ),
        ),
      );
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(title: const Text('Reset password')),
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
                      const Text(
                        'Enter your student email. If it has a SafelyGo account, we will email you a 6-digit code.',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        validator: validateEmail,
                        onFieldSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          labelText: 'Student email',
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        ErrorBanner(_error!),
                      ],
                      const SizedBox(height: 16),
                      BusyButton(
                        label: 'Send code',
                        busy: _busy,
                        onPressed: _send,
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
