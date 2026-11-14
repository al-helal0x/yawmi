// OWNER: Member 4. /login — email + password (sign in / sign up).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/env.dart';
import '../../shared/theme.dart';
import 'auth_controller.dart';
import 'auth_strings.dart';

class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});
  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    final auth = ref.read(authControllerProvider);
    final res = _signUp ? await auth.signUp(_email.text, _password.text) : await auth.signIn(_email.text, _password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.ok) {
      setState(() => _error = res.error);
    } else if (res.signUp == SignUpResult.needsEmailConfirmation) {
      setState(() {
        _info = AuthStrings.confirmEmail;
        _signUp = false;
      });
    } else {
      context.go('/today'); // the redirect sends new accounts on to /onboarding
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.event_note_rounded, size: 56, color: kBrand),
                  const SizedBox(height: 12),
                  Text(AuthStrings.appName, textAlign: TextAlign.center, style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                  Text(AuthStrings.tagline, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 28),
                  if (kIsDemo) ...[
                    Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(AuthStrings.demoNotice))),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: () => context.go('/today'), child: const Text(AuthStrings.continueDemo)),
                  ] else
                    Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            textDirection: TextDirection.ltr,
                            decoration: const InputDecoration(labelText: AuthStrings.email, border: OutlineInputBorder(), prefixIcon: Icon(Icons.mail_outline)),
                            validator: (v) {
                              final s = (v ?? '').trim();
                              if (s.isEmpty) return AuthStrings.required;
                              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return AuthStrings.invalidEmail;
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _password,
                            obscureText: _obscure,
                            autofillHints: const [AutofillHints.password],
                            textDirection: TextDirection.ltr,
                            decoration: InputDecoration(
                              labelText: AuthStrings.password,
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => _obscure = !_obscure)),
                            ),
                            validator: (v) {
                              if ((v ?? '').isEmpty) return AuthStrings.required;
                              if (_signUp && v!.length < 6) return AuthStrings.shortPassword;
                              return null;
                            },
                            onFieldSubmitted: (_) => _busy ? null : _submit(),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                          ],
                          if (_info != null) ...[
                            const SizedBox(height: 12),
                            Text(_info!, style: const TextStyle(color: kBrand)),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                : Text(_signUp ? AuthStrings.signUp : AuthStrings.signIn),
                          ),
                          TextButton(
                            onPressed: _busy ? null : () => setState(() {
                                  _signUp = !_signUp;
                                  _error = null;
                                  _info = null;
                                }),
                            child: Text(_signUp ? AuthStrings.toSignIn : AuthStrings.toSignUp),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
