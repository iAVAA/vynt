import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/chats_repo.dart';
import 'data/music_catalog.dart';
import 'data/posts_repo.dart';
import 'data/rooms_repo.dart';
import 'data/users_repo.dart';
import 'services/player_service.dart';
import 'services/presence.dart';
import 'services/spotify_service.dart';
import 'services/uploads.dart';
import 'state/feed_controller.dart';
import 'state/session.dart';
import 'state/theme_controller.dart';
import 'theme/app_theme.dart';
import 'ui/screens/auth/profile_setup_screen.dart';
import 'ui/screens/auth/welcome_screen.dart';
import 'ui/screens/shell/home_shell.dart';
import 'ui/screens/splash.dart';

class VyntApp extends StatelessWidget {
  const VyntApp({super.key, required this.theme, required this.spotify});

  final ThemeController theme;
  final SpotifyService spotify;

  @override
  Widget build(BuildContext context) {
    final catalog = MusicCatalog();
    final users = UsersRepo();
    return MultiProvider(
      providers: [
        Provider.value(value: catalog),
        Provider.value(value: users),
        Provider(create: (_) => PostsRepo()),
        Provider(create: (_) => ChatsRepo()),
        Provider(create: (_) => RoomsRepo()),
        Provider(create: (_) => Uploads()),
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: spotify),
        ChangeNotifierProvider(create: (_) => Session(users: users)),
        ChangeNotifierProvider(create: (_) => PlayerService(catalog: catalog, spotify: spotify)..loadPrefs()),
        ChangeNotifierProxyProvider<Session, FeedController>(
          create: (ctx) => FeedController(posts: ctx.read<PostsRepo>(), users: users),
          update: (_, session, feed) => feed!..attach(session.status == SessionStatus.ready ? session.uid : null),
        ),
        ProxyProvider2<Session, PlayerService, Presence>(
          create: (_) => Presence(users: users),
          update: (_, session, player, presence) => presence!..bind(session.uid, player, spotify),
          dispose: (_, p) => p.dispose(),
        ),
      ],
      child: Consumer<ThemeController>(
        builder: (context, theme, _) => MaterialApp(
          title: 'Vynt',
          debugShowCheckedModeBanner: false,
          theme: VyntTheme.light(),
          darkTheme: VyntTheme.dark(),
          themeMode: theme.mode,
          home: const _Root(),
        ),
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final status = context.select<Session, SessionStatus>((s) => s.status);
    // Presence must be created for its side effects.
    context.watch<Presence>();
    final child = switch (status) {
      SessionStatus.loading => const Splash(),
      SessionStatus.signedOut => const WelcomeScreen(),
      SessionStatus.needsProfile => const ProfileSetupScreen(),
      SessionStatus.ready => const HomeShell(),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      child: KeyedSubtree(key: ValueKey(status), child: child),
    );
  }
}
