import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/users_repo.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets/common.dart';

final usernamePattern = RegExp(r'^[a-z0-9._]{3,20}$');

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  final _username = TextEditingController();
  Timer? _debounce;
  bool? _available;
  String? _error;

  @override
  void initState() {
    super.initState();
    final session = context.read<Session>();
    _name = TextEditingController(text: session.me?.name ?? session.firebaseUser?.displayName ?? '');
    final suggestion = (session.firebaseUser?.email ?? '').split('@').first.toLowerCase().replaceAll(RegExp(r'[^a-z0-9._]'), '');
    if (suggestion.length >= 3) {
      _username.text = suggestion.length > 20 ? suggestion.substring(0, 20) : suggestion;
      _check(_username.text);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    _username.dispose();
    super.dispose();
  }

  void _check(String v) {
    _debounce?.cancel();
    setState(() => _available = null);
    final clean = v.trim().toLowerCase();
    if (!usernamePattern.hasMatch(clean)) return;
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final ok = await context.read<UsersRepo>().isUsernameAvailable(clean, exceptUid: context.read<Session>().uid);
      if (mounted && _username.text.trim().toLowerCase() == clean) setState(() => _available = ok);
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final error = await context.read<Session>().completeProfile(username: _username.text, name: _name.text);
    if (mounted && error != null) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final busy = context.select<Session, bool>((s) => s.busy);

    Widget? suffix;
    if (_available == true) suffix = const Icon(Icons.check_circle_rounded, color: Color(0xFF3DDC97));
    if (_available == false) suffix = Icon(Icons.cancel_rounded, color: Theme.of(context).colorScheme.error);

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () => context.read<Session>().signOut(),
            style: TextButton.styleFrom(foregroundColor: muted),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: VyntSpace.xl),
            children: [
              Text('Pick your name\non Vynt', style: t.displaySmall),
              const SizedBox(height: VyntSpace.sm),
              Text('Friends find you by your username. You can change it later.',
                  style: t.bodyLarge?.copyWith(color: muted)),
              const SizedBox(height: VyntSpace.xxl),
              TextFormField(
                controller: _username,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                onChanged: _check,
                decoration: InputDecoration(hintText: 'username', prefixText: '@', suffixIcon: suffix),
                validator: (v) {
                  final clean = (v ?? '').trim().toLowerCase();
                  if (!usernamePattern.hasMatch(clean)) {
                    return '3–20 characters: letters, numbers, dots and underscores.';
                  }
                  if (_available == false) return '@$clean is taken. Try another.';
                  return null;
                },
              ),
              const SizedBox(height: VyntSpace.md),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(hintText: 'Display name'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Add the name friends know you by.' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: VyntSpace.md),
                Text(_error!, style: t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: VyntSpace.xl),
              LoadingButton(label: 'Start listening', loading: busy, onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }
}
