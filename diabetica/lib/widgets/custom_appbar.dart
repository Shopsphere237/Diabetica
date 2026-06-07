import 'package:diabetica/screens/home/notificationScreen.dart';
import 'package:diabetica/screens/main_navigation.dart';
// Import your new notification screen here
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import 'package:diabetica/services/api_service.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback? onNotificationPressed;
  final bool showLeading;
  final bool showNotification;

  const CustomAppBar({
    super.key,
    required this.title,
    this.onNotificationPressed,
    this.showLeading = true,
    this.showNotification = true,
  });

  @override
  Size get preferredSize => const Size.fromHeight(70);

  @override
  Widget build(BuildContext context) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(70),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
          borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(24),
            bottomRight: Radius.circular(24),
          ),
        ),
        child: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Colors.transparent,
          elevation: 0,
          toolbarHeight: 70,
          centerTitle: true,
          leading: showLeading
              ? Center(
                  child: GestureDetector(
                    onTap: () {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const MainNavigation()),
                        (route) => false,
                      );
                    },
                    child: Container(
                      margin: const EdgeInsets.only(left: 12),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: AppTheme.primaryGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.medical_services,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                )
              : null,
          title: Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
              letterSpacing: 0.5,
            ),
          ),
          actions: showNotification
              ? [
                  Stack(
                    // Wrapped in a stack to add a small notification dot
                    alignment: Alignment.center,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.notifications_outlined),
                          color: AppTheme.primaryColor,
                          onPressed: onNotificationPressed ??
                              () {
                                // Default action: Navigate to Notification Screen
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const NotificationScreen(),
                                  ),
                                );
                              },
                        ),
                      ),
                      // Red dot — only when there are unread notifications.
                      Positioned(
                        top: 18,
                        right: 20,
                        child: FutureBuilder<Map<String, dynamic>>(
                          future: ApiService.getNotifications(),
                          builder: (context, snap) {
                            final unread =
                                (snap.data?['unread_count'] as int?) ?? 0;
                            if (unread == 0) return const SizedBox.shrink();
                            return Container(
                              height: 8,
                              width: 8,
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}
