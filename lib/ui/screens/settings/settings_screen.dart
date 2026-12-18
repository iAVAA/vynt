import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../services/player_service.dart';
import '../../../services/spotify_service.dart';
import '../../../state/session.dart';
import '../../../state/theme_controller.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../profile/edit_profile_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final theme = context.watch<ThemeController>();
    final session = context.watch<Session>();

    Widget group(String title, List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.xl, VyntSpace.page, VyntSpace.sm),
              child: Text(title, style: t.labelMedium?.copyWith(color: muted)),
            ),
            ...children,
          ],
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          group('Appearance', [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
              child: SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: VyntColors.magenta,
                  selectedForegroundColor: Colors.white,
                ),
                segments: const [
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
                  ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
                  ButtonSegment(value: ThemeMode.system, label: Text('Auto'), icon: Icon(Icons.brightness_auto_outlined)),
                ],
                selected: {theme.mode},
                onSelectionChanged: (s) => theme.setMode(s.first),
              ),
            ),
          ]),
          group('Spotify', const [_SpotifySection()]),
          group('Account', [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
              leading: const Icon(Icons.person_outline_rounded),
              title: const Text('Edit profile'),
              onTap: session.me == null ? null : () => push(context, EditProfileScreen(user: session.me!)),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Sign out'),
              onTap: () async {
                final ok = await confirm(context, title: 'Sign out?', message: 'You can sign back in any time.', confirmLabel: 'Sign out');
                if (!ok || !context.mounted) return;
                // Grab everything before popping: this screen's context goes away.
                final session = context.read<Session>();
                final nav = Navigator.of(context);
                await context.read<PlayerService>().stop();
                nav.popUntil((r) => r.isFirst);
                await session.signOut();
              },
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
              leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
              title: Text('Delete account', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () async {
                final ok = await confirm(
                  context,
                  title: 'Delete your account?',
                  message: 'Your sign-in will be removed for good. This can’t be undone.',
                  confirmLabel: 'Delete account',
                  destructive: true,
                );
                if (!ok || !context.mounted) return;
                final error = await context.read<Session>().deleteAccount();
                if (!context.mounted) return;
                if (error != null) {
                  showToast(context, error);
                } else {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                }
              },
            ),
          ]),
          group('About', [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('Open-source licenses'),
              onTap: () => showLicensePage(context: context, applicationName: 'Vynt'),
            ),
            Padding(
              padding: const EdgeInsets.all(VyntSpace.page),
              child: Text('Song previews and catalog data provided by Deezer.', style: t.bodySmall),
            ),
          ]),
          const SizedBox(height: 60),
        ],
      ),
    );
  }
}

class _SpotifySection extends StatelessWidget {
  const _SpotifySection();

  @override
  Widget build(BuildContext context) {
    final spotify = context.watch<SpotifyService>();
    final player = context.watch<PlayerService>();
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;

    if (!spotify.isConnected) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Link Spotify to play full songs instead of previews, keep rooms in sync on your Spotify app, and show friends what you’re playing there.',
              style: t.bodyMedium?.copyWith(color: muted),
            ),
            const SizedBox(height: VyntSpace.md),
            if (!spotify.isConfigured)
              Text('Spotify linking isn’t available in this build.', style: t.bodySmall)
            else
              LoadingButton(
                label: 'Link Spotify',
                icon: Icons.link_rounded,
                loading: spotify.busy,
                onPressed: () async {
                  final ok = await spotify.connect();
                  if (!context.mounted) return;
                  if (ok) {
                    showToast(context, 'Spotify linked');
                  } else if (spotify.lastError != null) {
                    showToast(context, spotify.lastError!);
                  }
                },
              ),
          ],
        ),
      );
    }

    final profile = spotify.profile;
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
          leading: profile?.imageUrl != null
              ? CoverArt(url: profile!.imageUrl, size: 40, circle: true)
              : const CircleAvatar(child: Icon(Icons.music_note_rounded)),
          title: Text(profile?.displayName ?? 'Spotify linked'),
          subtitle: Text(
            spotify.isPremium ? 'Premium' : 'Free account: full-song playback needs Premium',
            style: t.bodySmall,
          ),
          trailing: TextButton(
            onPressed: () async {
              await spotify.disconnect();
              await player.setPreferSpotify(false);
            },
            style: TextButton.styleFrom(foregroundColor: muted),
            child: const Text('Unlink'),
          ),
        ),
        SwitchListTile.adaptive(
          contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
          value: player.preferSpotify && spotify.isPremium,
          activeTrackColor: VyntColors.magenta,
          onChanged: spotify.isPremium ? player.setPreferSpotify : null,
          title: const Text('Play full songs on Spotify'),
          subtitle: Text('Keep the Spotify app open on this phone.', style: t.bodySmall?.copyWith(color: muted)),
        ),
      ],
    );
  }
}
