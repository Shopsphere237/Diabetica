import 'package:diabetica/core/theme/app_theme.dart';
import 'package:diabetica/screens/analysis/analysis_screen.dart';
import 'package:diabetica/screens/home/home_screen.dart';
import 'package:diabetica/screens/profile/profile_screen.dart';
import 'package:diabetica/screens/symptom/symptom_checker_screen.dart';
import 'package:flutter/material.dart';
import 'package:google_nav_bar/google_nav_bar.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  final GlobalKey<HomeScreenState> _homeKey = GlobalKey<HomeScreenState>();

  late final List<Widget> _screens = [
    HomeScreen(key: _homeKey),
    const AnalysisScreen(),
    const SymptomCheckerScreen(),
    const ProfileScreen(),
  ];

  void _onTabChange(int index) {
    setState(() {
      _currentIndex = index;
    });
    // Returning to Home → refresh so a scan just saved on another tab shows up.
    if (index == 0) {
      _homeKey.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    final Color activeColor = AppTheme.primaryColor;
    final Color inactiveColor = AppTheme.textLight;
    final Color backgroundColor = AppTheme.backgroundColor;
    const double iconSize = 24;
    const double padding = 14;

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: backgroundColor,
          boxShadow: [
            BoxShadow(
              blurRadius: 20,
              spreadRadius: 0,
              color: Colors.black.withOpacity(isDarkMode ? 0.3 : 0.08),
              offset: const Offset(0, -4),
            ),
            BoxShadow(
              blurRadius: 8,
              spreadRadius: 0,
              color: Colors.black.withOpacity(isDarkMode ? 0.2 : 0.04),
              offset: const Offset(0, -2),
            ),
          ],
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
          border: Border(
            top: BorderSide(
              color: isDarkMode
                  ? Colors.white.withOpacity(0.1)
                  : Colors.black.withOpacity(0.05),
              width: 1,
            ),
          ),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
          child: SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10),
              child: GNav(
                rippleColor: activeColor.withOpacity(0.1),
                hoverColor: activeColor.withOpacity(0.05),
                gap: 8,
                activeColor: activeColor,
                iconSize: iconSize,
                padding: const EdgeInsets.symmetric(
                  horizontal: padding,
                  vertical: 12,
                ),
                duration: const Duration(milliseconds: 500),
                tabBackgroundColor: activeColor.withOpacity(0.12),
                color: inactiveColor,
                selectedIndex: _currentIndex,
                onTabChange: _onTabChange,
                curve: Curves.easeInOutCubicEmphasized,
                haptic: true,
                tabBorderRadius: 16,
                textStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: activeColor,
                ),
                tabs: [
                  GButton(
                    icon: Icons.circle,
                    leading: ImageIcon(
                      AssetImage('assets/icons/home.png'),
                      size: 24,
                      color: _currentIndex == 0
                          ? AppTheme.primaryColor
                          : AppTheme.textLight,
                    ),
                    text: 'Home',
                  ),
                  GButton(
                    icon: Icons.circle,
                    leading: ImageIcon(
                      AssetImage('assets/icons/monitor.png'),
                      size: 24,
                      color: _currentIndex == 1
                          ? AppTheme.primaryColor
                          : AppTheme.textLight,
                    ),
                    text: 'Analysis',
                  ),
                  GButton(
                    icon: Icons.circle,
                    leading: ImageIcon(
                      AssetImage('assets/icons/symptom.png'),
                      size: 24,
                      color: _currentIndex == 2
                          ? AppTheme.primaryColor
                          : AppTheme.textLight,
                    ),
                    text: 'Symptoms',
                  ),
                  GButton(
                    icon: Icons.circle,
                    leading: ImageIcon(
                      AssetImage('assets/icons/user.png'),
                      size: 24,
                      color: _currentIndex == 3
                          ? AppTheme.primaryColor
                          : AppTheme.textLight,
                    ),
                    text: 'Profile',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
