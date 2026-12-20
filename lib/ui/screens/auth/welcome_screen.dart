import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/common.dart';
import '../../widgets/vinyl.dart';
import 'email_auth_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  // The one orchestrated entrance in the app: the record slides out of the
  // sleeve and starts turning.
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) VyntMotion.reduced(context) ? _intro.value = 1 : _intro.forward();
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Future<void> _social(Future<String?> Function() action) async {
    final error = await action();
    if (error != null && mounted) showToast(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final showApple = !kIsWeb && Platform.isIOS;
    final size = MediaQuery.sizeOf(context);
    final sleeve = (size.width * 0.52).clamp(160.0, 260.0);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: VyntSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: VyntSpace.lg),
              const Wordmark(size: 28),
              const Spacer(),
              AnimatedBuilder(
                animation: _intro,
                builder: (context, _) {
                  final p = Curves.easeOutCubic.transform((_intro.value * 1.3).clamp(0, 1));
                  final out = Curves.easeOutBack.transform(((_intro.value - 0.3) / 0.7).clamp(0, 1));
                  return Opacity(
                    opacity: p,
                    child: Transform.translate(
                      offset: Offset(0, 24 * (1 - p)),
                      child: _HeroSleeve(size: sleeve, out: out),
                    ),
                  );
                },
              ),
              const Spacer(),
              Text('Music is better\nwith your people.', style: t.displaySmall),
              const SizedBox(height: VyntSpace.md),
              Text(
                'Share what you’re playing, see what friends love, and listen together in real time.',
                style: t.bodyLarge?.copyWith(color: muted),
              ),
              const SizedBox(height: VyntSpace.xxl),
              if (showApple) ...[
                _SocialButton(
                  label: 'Continue with Apple',
                  icon: 'assets/icons/icon_apple.svg',
                  onTap: session.busy ? null : () => _social(session.signInWithApple),
                ),
                const SizedBox(height: VyntSpace.md),
              ],
              _SocialButton(
                label: 'Continue with Google',
                icon: 'assets/icons/icon_google.svg',
                onTap: session.busy ? null : () => _social(session.signInWithGoogle),
              ),
              const SizedBox(height: VyntSpace.md),
              FilledButton(
                onPressed: session.busy ? null : () => push(context, const EmailAuthScreen()),
                child: const Text('Continue with email'),
              ),
              const SizedBox(height: VyntSpace.lg),
              Center(
                child: Text(
                  'By continuing you agree to Vynt’s terms and privacy policy.',
                  style: t.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: VyntSpace.md),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroSleeve extends StatelessWidget {
  const _HeroSleeve({required this.size, required this.out});
  final double size;
  final double out;

  @override
  Widget build(BuildContext context) {
    final record = size * 0.94;
    return SizedBox(
      height: size,
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: size * 0.03 + size * 0.5 * out,
            top: (size - record) / 2,
            child: VinylRecord(size: record, spinning: out > 0.95, seed: 'vynt-hero'),
          ),
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(VyntRadii.sm),
              gradient: const LinearGradient(
                colors: [VyntColors.plum, Color(0xFF5A1670), VyntColors.magenta],
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                stops: [0.0, 0.55, 1.0],
              ),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 30, offset: const Offset(10, 16)),
              ],
            ),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Image.asset('assets/icons/logo/vynt_logo.png', width: size * 0.3, cacheWidth: 256),
                Text(
                  'side a\nyour friends',
                  style: TextStyle(
                    fontFamily: VyntFonts.display,
                    fontWeight: FontWeight.w700,
                    fontSize: size * 0.085,
                    height: 1.15,
                    color: VyntColors.haze,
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

class _SocialButton extends StatelessWidget {
  const _SocialButton({required this.label, required this.icon, required this.onTap});
  final String label;
  final String icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SvgPicture.asset(
            icon,
            width: 20,
            height: 20,
            colorFilter: icon.contains('apple')
                ? ColorFilter.mode(Theme.of(context).colorScheme.onSurface, BlendMode.srcIn)
                : null,
          ),
          const SizedBox(width: 10),
          Text(label),
        ],
      ),
    );
  }
}
