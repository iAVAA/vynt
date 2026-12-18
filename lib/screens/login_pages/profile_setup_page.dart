import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/app_routes.dart';
import '../main_page.dart';

class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({super.key});

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  bool _isCheckingUsername = false;
  bool? _usernameAvailable;
  bool _isSubmitting = false;
  String _errorMessage = '';

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String value) async {
    final clean = value.trim().toLowerCase().replaceAll(' ', '');
    if (clean.length < 3) {
      setState(() {
        _usernameAvailable = null;
        _isCheckingUsername = false;
      });
      return;
    }

    setState(() => _isCheckingUsername = true);

    // Small debounce
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    // Check if user is still typing the same value
    if (_usernameController.text.trim().toLowerCase() != clean) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final available = await authProvider.isUsernameAvailable(clean);

    if (!mounted) return;
    setState(() {
      _usernameAvailable = available;
      _isCheckingUsername = false;
    });
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final username = _usernameController.text.trim().toLowerCase().replaceAll(' ', '');

    if (name.isEmpty) {
      setState(() => _errorMessage = 'Please enter your display name.');
      return;
    }
    if (username.length < 3) {
      setState(() => _errorMessage = 'Username must be at least 3 characters.');
      return;
    }
    if (_usernameAvailable == false) {
      setState(() => _errorMessage = 'This username is already taken.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = '';
    });

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) throw Exception('No authenticated user');

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      await authProvider.setupProfile(uid, username, name);

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          roundedPageRoute(const Home()),
          (_) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'Something went wrong. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              // Heading
              Text(
                'Set up your profile',
                style: TextStyle(
                  fontFamily: 'AB',
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: textTheme.bodyLarge?.color,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Choose how others will see you on Vynt.',
                style: TextStyle(
                  fontSize: 15,
                  color: textTheme.bodySmall?.color,
                ),
              ),
              const SizedBox(height: 40),

              // Display name
              Text(
                'Display Name',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textTheme.bodySmall?.color,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: 'Your name (e.g. Lorenzo Iava)',
                  hintStyle: TextStyle(color: textTheme.bodySmall?.color?.withValues(alpha: 0.6)),
                  filled: true,
                  fillColor: colorScheme.secondary,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: Icon(CupertinoIcons.person, color: textTheme.bodySmall?.color),
                ),
                style: TextStyle(color: textTheme.bodyLarge?.color),
              ),
              const SizedBox(height: 24),

              // Username
              Text(
                'Username',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textTheme.bodySmall?.color,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _usernameController,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                onChanged: _onUsernameChanged,
                decoration: InputDecoration(
                  hintText: 'yourhandle',
                  hintStyle: TextStyle(color: textTheme.bodySmall?.color?.withValues(alpha: 0.6)),
                  filled: true,
                  fillColor: colorScheme.secondary,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 14, right: 6),
                    child: Text(
                      '@',
                      style: TextStyle(
                        color: colorScheme.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        height: 2.4,
                      ),
                    ),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                  suffixIcon: _isCheckingUsername
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : _usernameAvailable == null
                          ? null
                          : Icon(
                              _usernameAvailable! ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.xmark_circle_fill,
                              color: _usernameAvailable! ? Colors.green : Colors.red,
                            ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: _usernameAvailable == null
                        ? BorderSide.none
                        : BorderSide(
                            color: _usernameAvailable! ? Colors.green : Colors.red,
                            width: 1.5,
                          ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: _usernameAvailable == false ? Colors.red : colorScheme.primary,
                      width: 1.5,
                    ),
                  ),
                ),
                style: TextStyle(color: textTheme.bodyLarge?.color),
              ),

              // Username availability hint
              if (_usernameAvailable != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    _usernameAvailable! ? '✓ Username available' : '✗ Username already taken',
                    style: TextStyle(
                      fontSize: 12,
                      color: _usernameAvailable! ? Colors.green : Colors.red,
                    ),
                  ),
                ),

              if (_errorMessage.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _errorMessage,
                    style: const TextStyle(color: Colors.red, fontSize: 13),
                  ),
                ),

              const SizedBox(height: 40),

              // Submit button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: CupertinoButton.filled(
                  borderRadius: BorderRadius.circular(16),
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const CupertinoActivityIndicator(color: Colors.white)
                      : const Text(
                          'Continue',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
