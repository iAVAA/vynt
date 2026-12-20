import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets/common.dart';

class EmailAuthScreen extends StatefulWidget {
  const EmailAuthScreen({super.key});

  @override
  State<EmailAuthScreen> createState() => _EmailAuthScreenState();
}

class _EmailAuthScreenState extends State<EmailAuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final session = context.read<Session>();
    final error = _signUp
        ? await session.signUpWithEmail(_email.text, _password.text)
        : await session.signInWithEmail(_email.text, _password.text);
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
    } else {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Enter your email above, then tap “Forgot password?” again.');
      return;
    }
    final error = await context.read<Session>().resetPassword(email);
    if (!mounted) return;
    showToast(context, error ?? 'Check $email for a reset link.');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final busy = context.select<Session, bool>((s) => s.busy);

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: VyntSpace.xl),
            children: [
              AnimatedSwitcher(
                duration: VyntMotion.medium,
                child: Text(
                  _signUp ? 'Create your account' : 'Welcome back',
                  key: ValueKey(_signUp),
                  style: t.displaySmall,
                ),
              ),
              const SizedBox(height: VyntSpace.sm),
              Text(
                _signUp ? 'You’ll pick a username next.' : 'Sign in with your email and password.',
                style: t.bodyLarge?.copyWith(color: muted),
              ),
              const SizedBox(height: VyntSpace.xxl),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: 'Email'),
                validator: (v) => (v == null || !v.contains('@') || !v.contains('.'))
                    ? 'Enter a valid email address.'
                    : null,
              ),
              const SizedBox(height: VyntSpace.md),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Password',
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: muted),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Enter your password.';
                  if (_signUp && v.length < 8) return 'Use at least 8 characters.';
                  return null;
                },
              ),
              if (!_signUp)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(onPressed: _forgot, child: const Text('Forgot password?')),
                ),
              AnimatedSize(
                duration: VyntMotion.fast,
                child: _error == null
                    ? const SizedBox(height: VyntSpace.md)
                    : Padding(
                        padding: const EdgeInsets.symmetric(vertical: VyntSpace.md),
                        child: Text(_error!, style: t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error)),
                      ),
              ),
              LoadingButton(
                label: _signUp ? 'Create account' : 'Sign in',
                loading: busy,
                onPressed: _submit,
              ),
              const SizedBox(height: VyntSpace.lg),
              Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    _signUp = !_signUp;
                    _error = null;
                  }),
                  child: Text(_signUp ? 'I already have an account' : 'New here? Create an account'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
