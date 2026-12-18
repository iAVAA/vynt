import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/pressable.dart';
import '../compose/compose_sheet.dart';
import '../discover/discover_screen.dart';
import '../feed/feed_screen.dart';
import '../player/mini_player.dart';
import '../profile/profile_screen.dart';
import '../rooms/rooms_screen.dart';
import '../../../state/session.dart';

/// Lets any tab scroll its list back to the top when its icon is tapped again.
class TabScroll extends InheritedWidget {
  const TabScroll({super.key, required this.controllers, required super.child});
  final List<ScrollController> controllers;

  static ScrollController of(BuildContext context, int tab) =>
      context.dependOnInheritedWidgetOfExactType<TabScroll>()!.controllers[tab];

  @override
  bool updateShouldNotify(TabScroll oldWidget) => false;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final _controllers = List.generate(4, (_) => ScrollController());
  final _built = <int>{0};

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _select(int i) {
    if (i == _index) {
      final c = _controllers[i];
      if (c.hasClients) {
        c.animateTo(0, duration: VyntMotion.slow, curve: VyntMotion.emphasized);
      }
      return;
    }
    setState(() {
      _index = i;
      _built.add(i);
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.select<Session, String?>((s) => s.uid);
    // Signing out rebuilds this once before the welcome screen replaces it.
    if (uid == null) return const Scaffold();
    final pages = <Widget>[
      const FeedScreen(),
      const DiscoverScreen(),
      const RoomsScreen(),
      ProfileScreen(uid: uid, isTab: true),
    ];
    return TabScroll(
      controllers: _controllers,
      child: Scaffold(
        extendBody: true,
        body: Stack(
          children: [
            // Tabs are built lazily on first visit, then kept alive.
            for (var i = 0; i < pages.length; i++)
              Offstage(
                offstage: i != _index,
                child: TickerMode(
                  enabled: i == _index,
                  child: _built.contains(i) ? pages[i] : const SizedBox.shrink(),
                ),
              ),
          ],
        ),
        bottomNavigationBar: _BottomDock(index: _index, onSelect: _select),
      ),
    );
  }
}

class _BottomDock extends StatelessWidget {
  const _BottomDock({required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottom > 0 ? bottom : 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          const SizedBox(height: 8),
          _NavBar(index: index, onSelect: onSelect),
        ],
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = VyntPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(VyntRadii.pill),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: (isDark ? const Color(0xFF250B33) : Colors.white).withValues(alpha: isDark ? 0.78 : 0.86),
            borderRadius: BorderRadius.circular(VyntRadii.pill),
            border: Border.all(color: palette.line, width: 0.8),
          ),
          child: Row(
            children: [
              _item(context, 0, Icons.home_outlined, Icons.home_rounded, 'Home'),
              _item(context, 1, Icons.search_rounded, Icons.manage_search_rounded, 'Discover'),
              Expanded(child: Center(child: _RecordButton(onTap: () => sheet(context, const ComposeSheet(), full: true)))),
              _item(context, 2, Icons.headphones_outlined, Icons.headphones_rounded, 'Rooms'),
              _item(context, 3, Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int i, IconData icon, IconData active, String label) {
    final selected = i == index;
    final muted = VyntPalette.of(context).textMuted;
    return Expanded(
      child: Pressable(
        onTap: () => onSelect(i),
        semanticLabel: label,
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSwitcher(
                duration: VyntMotion.fast,
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Icon(
                  selected ? active : icon,
                  key: ValueKey(selected),
                  size: 26,
                  color: selected ? Theme.of(context).colorScheme.onSurface : muted,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: VyntMotion.medium,
                curve: VyntMotion.emphasized,
                width: selected ? 16 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: VyntColors.magenta,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The share button is a small record: tap to post what you're playing.
class _RecordButton extends StatelessWidget {
  const _RecordButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      haptic: false,
      semanticLabel: 'Share a track',
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: VyntColors.brandGradient,
          boxShadow: [
            BoxShadow(color: VyntColors.magenta.withValues(alpha: 0.45), blurRadius: 16, offset: const Offset(0, 6)),
          ],
        ),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
      ),
    );
  }
}
