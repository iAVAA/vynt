import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:crystal_navigation_bar/crystal_navigation_bar.dart';

import 'package:vynt/controllers/scroll_monitor.dart';

class CustomNavigationBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemTapped;
  final List<Widget> pages;
  final ScrollMonitor scrollMonitor;

  const CustomNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onItemTapped,
    required this.pages,
    required this.scrollMonitor,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        pages[selectedIndex],
        _ReactiveNavBar(
          selectedIndex: selectedIndex,
          onItemTapped: onItemTapped,
        ),
      ],
    );
  }
}

class _ReactiveNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemTapped;

  const _ReactiveNavBar({
    required this.selectedIndex,
    required this.onItemTapped,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textColor = Theme.of(context).textTheme.bodyLarge?.color;
    final hideDistance = MediaQuery.of(context).size.height * 0.14 + 24;

    return Selector<ScrollMonitor, double>(
      selector: (_, monitor) => monitor.navBarHideProgress,
      builder: (context, hideProgress, child) {
        return Positioned(
          left: 0,
          right: 0,
          bottom: -hideProgress * hideDistance,
          child: Opacity(
            opacity: (1.0 - hideProgress * 0.6).clamp(0.0, 1.0),
            child: child!,
          ),
        );
      },
      child: CrystalNavigationBar(
        currentIndex: selectedIndex,
        unselectedItemColor: textColor,
        splashColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        backgroundColor: colorScheme.secondary.withValues(alpha: 0.72),
        onTap: onItemTapped,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        items: [
          CrystalNavigationBarItem(
            icon: CupertinoIcons.house_fill,
            unselectedIcon: CupertinoIcons.house,
            selectedColor: colorScheme.tertiary,
          ),
          CrystalNavigationBarItem(
            icon: CupertinoIcons.search,
            unselectedIcon: CupertinoIcons.search,
            selectedColor: colorScheme.tertiary,
          ),
          CrystalNavigationBarItem(
            icon: CupertinoIcons.add_circled_solid,
            unselectedIcon: CupertinoIcons.add_circled,
            selectedColor: colorScheme.tertiary,
          ),
          CrystalNavigationBarItem(
            icon: CupertinoIcons.music_albums_fill,
            unselectedIcon: CupertinoIcons.music_albums,
            selectedColor: colorScheme.tertiary,
          ),
          CrystalNavigationBarItem(
            icon: CupertinoIcons.person_fill,
            unselectedIcon: CupertinoIcons.person,
            selectedColor: colorScheme.tertiary,
          ),
        ],
      ),
    );
  }
}
