import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import 'enter_code_screen.dart';
import '../../widgets/glass/glass.dart';

/// Create an account. Everyone who signs up is a student; only the project
/// owner can make someone staff (in the Supabase dashboard).
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, required this.auth});
  final AuthService auth;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final signedIn = await widget.auth.signUp(
        name: _name.text,
        email: _email.text,
        password: _password.text,
      );
      if (!mounted) return;
      if (signedIn) {
        // "Confirm email" is off in Supabase: we are already logged in.
        Navigator.popUntil(context, (route) => route.isFirst);
      } else {
        // "Confirm email" is on: Supabase emailed a code to enter first.
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => EnterCodeScreen(
              auth: widget.auth,
              email: _email.text.trim(),
              kind: CodeKind.signUp,
            ),
          ),
        );
      }
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(title: const Text('Create account')),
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
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        validator: validateName,
                        decoration: const InputDecoration(
                          labelText: 'Your name',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        validator: validateEmail,
                        decoration: const InputDecoration(
                          labelText: 'Student email',
                        ),
                      ),
                      const SizedBox(height: 12),
                      PasswordField(
                        controller: _password,
                        label: 'Password (8+ characters)',
                        validator: validatePassword,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 12),
                      PasswordField(
                        controller: _confirm,
                        label: 'Confirm password',
                        validator: (v) => v != _password.text
                            ? 'The passwords do not match'
                            : null,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _createAccount(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        ErrorBanner(_error!),
                      ],
                      const SizedBox(height: 16),
                      BusyButton(
                        label: 'Create account',
                        busy: _busy,
                        onPressed: _createAccount,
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
