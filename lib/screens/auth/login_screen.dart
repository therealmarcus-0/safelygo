import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../helpers.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import 'forgot_password_screen.dart';
import 'legal_screen.dart';
import 'sign_up_screen.dart';
import '../../widgets/glass/glass.dart';

/// Screen 1 in PLAN.md: logo, log in, create account, forgot password,
/// privacy and terms links at the bottom.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.auth});
  final AuthService auth;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signIn(email: _email.text, password: _password.text);
      // On success the AuthGate notices the new login and shows the app.
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: AppLogo()).enter(context),
                        const SizedBox(height: 28),
                        // The form sits on a pane of glass over the moving colors.
                        GlassPanel(
                          radius: 28,
                          padding: const EdgeInsets.all(20),
                          child: Form(
                            key: _form,
                            child: AutofillGroup(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TextFormField(
                                    controller: _email,
                                    keyboardType: TextInputType.emailAddress,
                                    autocorrect: false,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [AutofillHints.email],
                                    validator: validateEmail,
                                    decoration: const InputDecoration(
                                      labelText: 'Student email',
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  PasswordField(
                                    controller: _password,
                                    validator: (v) => (v == null || v.isEmpty)
                                        ? 'Enter your password'
                                        : null,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) => _logIn(),
                                  ),
                                  if (_error != null) ...[
                                    const SizedBox(height: 12),
                                    ErrorBanner(_error!),
                                  ],
                                  const SizedBox(height: 16),
                                  BusyButton(
                                    label: 'Continue with student email',
                                    busy: _busy,
                                    onPressed: _logIn,
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => SignUpScreen(
                                                auth: widget.auth,
                                              ),
                                            ),
                                          ),
                                    child: const Text('Create account'),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  ForgotPasswordScreen(
                                                    auth: widget.auth,
                                                  ),
                                            ),
                                          ),
                                    child: const Text('Forgot password?'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ).enter(
                          context,
                          delay: const Duration(milliseconds: 140),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: () =>
                        LegalScreen.open(context, LegalPage.privacy),
                    child: const Text('Privacy policy'),
                  ),
                  const Text('·'),
                  TextButton(
                    onPressed: () => LegalScreen.open(context, LegalPage.terms),
                    child: const Text('Terms'),
                  ),
                ],
              ),
            ).enter(context, delay: const Duration(milliseconds: 280)),
          ],
        ),
      ),
    );
  }
}
