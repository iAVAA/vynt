import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'package:vynt/controllers/theme_controller.dart';
import 'package:vynt/providers/auth_provider.dart';
import 'package:vynt/screens/login_pages/main_login_page.dart';
import 'package:vynt/screens/nav_bar_pages/edit_profile_page.dart';
import 'package:vynt/widgets/common/safe_network_image.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Future<void> _logout() async {
    final confirmed = await _confirm(
      title: 'Log Out',
      message: 'Are you sure you want to log out of Vynt?',
      confirmLabel: 'Log Out',
      isDestructive: true,
    );
    if (confirmed != true) return;
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainLoginPage()),
      (_) => false,
    );
  }

  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> _deleteAccount() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final confirmed = await _confirm(
      title: 'Delete Account',
      message:
          'This will permanently delete your account and all data. This cannot be undone.',
      confirmLabel: 'Delete Account',
      isDestructive: true,
    );
    if (confirmed != true) return;

    final providers = user.providerData.map((e) => e.providerId).toList();
    AuthCredential? credential;

    try {
      if (providers.contains('password')) {
        final password = await _promptPassword();
        if (password == null || password.isEmpty) return;
        _showLoading('Re-authenticating…');
        credential = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );
      } else if (providers.contains('google.com')) {
        final ok = await _confirmReauth('Google');
        if (!ok) return;
        _showLoading('Signing in with Google…');
        final gUser = await GoogleSignIn().signIn();
        final gAuth = await gUser?.authentication;
        if (gAuth == null) {
          if (mounted) Navigator.pop(context);
          return;
        }
        credential = GoogleAuthProvider.credential(
          accessToken: gAuth.accessToken,
          idToken: gAuth.idToken,
        );
      } else if (providers.contains('apple.com')) {
        final ok = await _confirmReauth('Apple');
        if (!ok) return;
        _showLoading('Signing in with Apple…');
        final rawNonce = generateNonce();
        final nonce = _sha256ofString(rawNonce);
        final appleCred = await SignInWithApple.getAppleIDCredential(
          scopes: [
            AppleIDAuthorizationScopes.email,
            AppleIDAuthorizationScopes.fullName,
          ],
          nonce: nonce,
        );
        credential = OAuthProvider('apple.com').credential(
          idToken: appleCred.identityToken,
          rawNonce: rawNonce,
        );
      }

      if (credential != null) {
        await user.reauthenticateWithCredential(credential);
      }
      if (mounted) {
        Navigator.pop(context);
        _showLoading('Deleting account…');
      }
      await user.delete();
      if (mounted) {
        Navigator.pop(context);
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const MainLoginPage()),
          (_) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        Navigator.pop(context);
        _showError(e.message ?? 'Authentication error. Please try again.');
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        _showError('Error: $e');
      }
    }
  }

  void _showLoading(String msg) {
    showCupertinoDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => CupertinoAlertDialog(
        content: Row(
          children: [
            const CupertinoActivityIndicator(),
            const SizedBox(width: 16),
            Expanded(child: Text(msg)),
          ],
        ),
      ),
    );
  }

  void _showError(String msg) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Error'),
        content: Text(msg),
        actions: [
          CupertinoDialogAction(
            child: const Text('OK'),
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    bool isDestructive = false,
  }) {
    return showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          CupertinoDialogAction(
            isDestructiveAction: isDestructive,
            child: Text(confirmLabel),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
  }

  Future<String?> _promptPassword() {
    final ctrl = TextEditingController();
    return showCupertinoDialog<String>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Enter Password'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: ctrl,
            obscureText: true,
            placeholder: 'Password',
            placeholderStyle: const TextStyle(color: Colors.grey),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Confirm'),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmReauth(String provider) async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text('$provider Sign-In Required'),
        content: Text('Re-authenticate with $provider to delete your account.'),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          CupertinoDialogAction(
            child: const Text('Sign In'),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final themeController = Provider.of<ThemeController>(context);
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUserModel;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        forceMaterialTransparency: true,
        elevation: 0,
        leading: IconButton(
          icon: Icon(CupertinoIcons.back, color: textTheme.bodyLarge?.color),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Settings',
          style: TextStyle(
            color: textTheme.bodyLarge?.color,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        children: [
          // Profile Card
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              CupertinoPageRoute(builder: (_) => const EditProfilePage()),
            ),
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colorScheme.secondary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [colorScheme.tertiary, colorScheme.primary],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    padding: const EdgeInsets.all(2.5),
                    child: SafeNetworkAvatar(
                      imageUrl: user?.profileImageUrl,
                      radius: 28,
                      backgroundColor: colorScheme.secondary,
                      fallback: Icon(
                        Icons.person_rounded,
                        color: colorScheme.primary.withValues(alpha: 0.5),
                        size: 30,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Vynt User',
                          style: TextStyle(
                            color: textTheme.bodyLarge?.color,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.username != null
                              ? '@${user!.username}'
                              : (FirebaseAuth.instance.currentUser?.email ?? ''),
                          style: TextStyle(
                            color: textTheme.bodySmall?.color,
                            fontSize: 13,
                          ),
                        ),
                        if (user?.bio != null && user!.bio!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            user.bio!,
                            style: TextStyle(
                              color: textTheme.bodySmall?.color,
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    CupertinoIcons.chevron_right,
                    size: 16,
                    color: textTheme.bodySmall?.color,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Appearance
          const _SectionLabel(label: 'Appearance'),
          _SettingsCard(
            children: [
              _SwitchRow(
                icon: themeController.isDarkMode
                    ? CupertinoIcons.moon_fill
                    : CupertinoIcons.sun_max_fill,
                iconBg: themeController.isDarkMode
                    ? const Color(0xFF5C5CE0)
                    : const Color(0xFFFFAA00),
                label: 'Dark Mode',
                value: themeController.isDarkMode,
                onChanged: (_) {
                  HapticFeedback.lightImpact();
                  themeController.toggleTheme();
                },
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Account
          const _SectionLabel(label: 'Account'),
          _SettingsCard(
            children: [
              _TapRow(
                icon: CupertinoIcons.square_arrow_left_fill,
                iconBg: const Color(0xFFE67E22),
                label: 'Log Out',
                onTap: _logout,
                showChevron: false,
              ),
            ],
          ),

          const SizedBox(height: 8),

          _SettingsCard(
            children: [
              _TapRow(
                icon: CupertinoIcons.trash_fill,
                iconBg: const Color(0xFFE74C3C),
                label: 'Delete Account',
                labelColor: const Color(0xFFE74C3C),
                onTap: _deleteAccount,
                showChevron: false,
              ),
            ],
          ),

          // Footer
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              children: [
                Image.asset(
                  'assets/icons/logo/vynt_logo.png',
                  height: 28,
                  color: colorScheme.primary.withValues(alpha: 0.3),
                ),
                const SizedBox(height: 6),
                Text(
                  'Vynt v1.0.0',
                  style: TextStyle(
                    color: textTheme.bodySmall?.color?.withValues(alpha: 0.4),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 6),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondary,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

Widget _iconBox(IconData icon, Color bg) {
  return Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
    child: Icon(icon, color: Colors.white, size: 17),
  );
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.icon,
    required this.iconBg,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          _iconBox(icon, iconBg),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: textTheme.bodyLarge?.color,
                fontSize: 15,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          CupertinoSwitch(
            value: value,
            activeTrackColor: colorScheme.primary,
            onChanged: (v) {
              HapticFeedback.lightImpact();
              onChanged(v);
            },
          ),
        ],
      ),
    );
  }
}

class _TapRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String label;
  final Color? labelColor;
  final VoidCallback? onTap;
  final bool showChevron;

  const _TapRow({
    required this.icon,
    required this.iconBg,
    required this.label,
    this.labelColor,
    this.onTap,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _iconBox(icon, iconBg),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: labelColor ?? textTheme.bodyLarge?.color,
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            if (showChevron)
              Icon(
                CupertinoIcons.chevron_right,
                size: 14,
                color: textTheme.bodySmall?.color,
              ),
          ],
        ),
      ),
    );
  }
}
