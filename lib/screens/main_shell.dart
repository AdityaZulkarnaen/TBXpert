import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/floating_nav_bar.dart';
import 'consult_screen.dart';
import 'home_screen.dart';
import 'medicine_screen.dart';
import 'profile_screen.dart';

/// Top-level shell: hosts the four main tabs and the floating bottom nav.
/// State is kept across tab switches via [IndexedStack].
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialIndex = 0});

  /// Tab to open on first build. 0 = Home, 1 = Diagnose (mic), 2 = Consult,
  /// 3 = Profile.
  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialIndex;

  late final List<Widget> _tabs = <Widget>[
    const MedicineScreen(),
    HomeScreen(onConsult: _goToConsult),
    const ConsultScreen(),
    const ProfileScreen(),
  ];

  /// Switches to the Consult tab (index 2); passed to [HomeScreen] so the
  /// screening result can route the user into the AI chat.
  void _goToConsult() => setState(() => _index = 2);

  static const List<NavBarItem> _navItems = <NavBarItem>[
    NavBarItem(icon: Icons.home_rounded, label: 'Home'),
    NavBarItem(icon: Icons.mic_rounded, label: 'Diagnose'),
    NavBarItem(icon: Icons.chat_bubble_rounded, label: 'Consult'),
    NavBarItem(icon: Icons.person_rounded, label: 'Profile'),
  ];

  static const List<String> _titles = <String>[
    'TBXpert',
    'Diagnose',
    'Consult',
    'Profile',
  ];

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _statusBarStyle(context),
      child: Scaffold(
        // Keyboard is allowed to overlap the bottom nav; individual screens
        // (e.g. Consult) handle the keyboard inset on their own input fields.
        resizeToAvoidBottomInset: false,
        appBar: null,
        body: IndexedStack(index: _index, children: _tabs),
        bottomNavigationBar: FloatingNavBar(
          currentIndex: _index,
          onTap: (i) => setState(() => _index = i),
          items: _navItems,
        ),
      ),
    );
  }

  SystemUiOverlayStyle _statusBarStyle(BuildContext context) {
    final bool isConsult = _index == 2;
    final Color statusColor = isConsult
        ? Colors.white
        : Theme.of(context).scaffoldBackgroundColor;
    return SystemUiOverlayStyle.dark.copyWith(
      statusBarColor: statusColor,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    );
  }
}
