import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final data = await ApiService.getNotifications();
      if (mounted) {
        setState(() {
          _notifications =
              List<Map<String, dynamic>>.from(data['notifications']);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAsRead(String id, int index) async {
    if (_notifications[index]['read'] == true) return;
    setState(() => _notifications[index]['read'] = true);
    try {
      await ApiService.markNotificationRead(id);
    } catch (_) {}
  }

  Future<void> _markAllRead() async {
    setState(() {
      for (final n in _notifications) {
        n['read'] = true;
      }
    });
    try {
      await ApiService.markAllNotificationsRead();
    } catch (_) {}
  }

  int get _unread => _notifications.where((n) => n['read'] != true).length;

  // Icon + color per notification type.
  (IconData, Color) _style(String type) {
    switch (type) {
      case 'scan':
        return (Icons.remove_red_eye_outlined, AppTheme.primaryColor);
      case 'symptom_alert':
        return (Icons.fact_check_outlined, AppTheme.accent);
      case 'medical':
        return (Icons.medical_information_outlined, AppTheme.warning);
      case 'profile':
        return (Icons.person_outline, const Color(0xFF6C63FF));
      default:
        return (Icons.notifications_none, AppTheme.primaryColor);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(
        title: const Text('Notifications',
            style: TextStyle(
                color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
        backgroundColor: AppTheme.scaffoldBg,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: AppTheme.textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_unread > 0)
            TextButton.icon(
              onPressed: _markAllRead,
              icon: const Icon(Icons.done_all, size: 18),
              label: const Text('Read all'),
              style: TextButton.styleFrom(
                  foregroundColor: AppTheme.primaryColor),
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryColor))
          : _notifications.isEmpty
              ? _emptyState()
              : RefreshIndicator(
                  color: AppTheme.primaryColor,
                  onRefresh: _loadNotifications,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: _notifications.length,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemBuilder: (context, index) =>
                        _tile(_notifications[index], index),
                  ),
                ),
    );
  }

  Widget _tile(Map<String, dynamic> notif, int index) {
    final isRead = notif['read'] == true;
    final title = notif['title'] ?? 'Notification';
    final body = notif['message'] ?? '';
    final type = (notif['type'] ?? '').toString();
    final dateStr = (notif['created_at'] ?? '').toString();
    final shortDate = dateStr.length >= 16 ? dateStr.substring(0, 16) : dateStr;
    final (icon, color) = _style(type);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radius),
          onTap: () => _markAsRead(notif['_id'], index),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isRead ? Colors.white : color.withOpacity(0.06),
              borderRadius: BorderRadius.circular(AppTheme.radius),
              border: Border.all(
                color: isRead ? AppTheme.border : color.withOpacity(0.35),
              ),
              boxShadow: AppTheme.cardShadow,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: isRead
                                    ? FontWeight.w600
                                    : FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          if (!isRead)
                            Container(
                              width: 9,
                              height: 9,
                              margin: const EdgeInsets.only(left: 8, top: 4),
                              decoration:
                                  BoxDecoration(color: color, shape: BoxShape.circle),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                            height: 1.4),
                      ),
                      if (shortDate.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.schedule,
                                size: 13, color: AppTheme.textLight),
                            const SizedBox(width: 4),
                            Text(shortDate,
                                style: const TextStyle(
                                    fontSize: 12, color: AppTheme.textLight)),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.notifications_none,
                  size: 44, color: AppTheme.primaryColor),
            ),
            const SizedBox(height: 18),
            const Text('No notifications yet',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary)),
            const SizedBox(height: 6),
            Text(
              'Your scans, symptom checks and updates will show up here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14, color: AppTheme.textSecondary, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
