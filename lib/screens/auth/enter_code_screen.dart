import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../../widgets/glass/glass.dart';

/// Type the code from the email. Used both to confirm a new account and to
/// reset a password. When the code is right, the person is logged in and the
/// AuthGate takes over (for a reset it shows the "new password" screen).
class EnterCodeScreen extends StatefulWidget {
  const EnterCodeScreen({
    super.key,
    required this.auth,
    required this.email,
    required this.kind,
  });
  final AuthService auth;
  final String email;
  final CodeKind kind;

  @override
  State<EnterCodeScreen> createState() => _EnterCodeScreenState();
}

class _EnterCodeScreenState extends State<EnterCodeScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (code.length < 6) {
      setState(() => _error = 'Enter the 6-digit code from the email.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.verifyCode(
        email: widget.email,
        code: code,
        kind: widget.kind,
      );
      if (!mounted) return;
      // Go back to the very first screen; the AuthGate decides what to show now.
      Navigator.popUntil(context, (route) => route.isFirst);
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isReset = widget.kind == CodeKind.recovery;
    return GlassScaffold(
      appBar: AppBar(
        title: Text(isReset ? 'Enter reset code' : 'Confirm your email'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: GlassPanel(radius: 28, padding: const EdgeInsets.all(20), child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isReset
                        ? 'If ${widget.email} has an account, a 6-digit code is on its way. Type it here.'
                        : 'We sent a 6-digit code to ${widget.email}. Type it here.',
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.headlineMedium?.copyWith(letterSpacing: 8),
                    onSubmitted: (_) => _verify(),
                    decoration: const InputDecoration(labelText: 'Code'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    ErrorBanner(_error!),
                  ],
                  const SizedBox(height: 16),
                  BusyButton(
                    label: 'Continue',
                    busy: _busy,
                    onPressed: _verify,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.popUntil(
                            context,
                            (route) => route.isFirst,
                          ),
                    child: const Text('Start over'),
                  ),
                ],
              )),
            ),
          ),
        ),
      ),
    );
  }
}
