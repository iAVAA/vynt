import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:vynt/screens/nav_bar_pages/feed_page.dart';
import 'package:vynt/screens/nav_bar_pages/library_page.dart';
import 'package:vynt/screens/nav_bar_pages/discover_page.dart';
import 'package:vynt/screens/nav_bar_pages/profile_page.dart';
import 'package:vynt/widgets/nav_bar_widgets/navigation_bar.dart';
import 'package:vynt/widgets/nav_bar_pages_widgets/add_post_widget.dart';
import 'package:vynt/controllers/scroll_monitor.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int _selectedIndex = 0;

  static const Map<int, String> _tabScrollKeys = {
    0: 'feed',
    1: 'discover',
    3: 'library',
    4: 'profile',
  };

  static const List<Widget> _pages = <Widget>[
    Feed(),
    Discover(),
    SizedBox.shrink(), // Placeholder for "add post" (handled via modal)
    LibraryPage(),
    Profile(),
  ];

  void _onItemTapped(int index) {
    final scrollMonitor = Provider.of<ScrollMonitor>(context, listen: false);
    HapticFeedback.selectionClick();

    if (index == 2) {
      _showAddPostWidget();
      return;
    }

    if (index == _selectedIndex) {
      final key = _tabScrollKeys[index];
      if (key != null) {
        scrollMonitor.scrollToTop(key);
      }
      return;
    }

    scrollMonitor.resetNavBar();
    setState(() {
      _selectedIndex = index;
    });
  }

  void _showAddPostWidget() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return const AddPostWidget();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scrollMonitor = Provider.of<ScrollMonitor>(context, listen: false);

    return Scaffold(
      extendBody: true,
      resizeToAvoidBottomInset: false,
      body: CustomNavigationBar(
        selectedIndex: _selectedIndex,
        onItemTapped: _onItemTapped,
        pages: _pages,
        scrollMonitor: scrollMonitor,
      ),
    );
  }
}
