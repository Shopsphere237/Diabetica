import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// On-device system notifications via flutter_local_notifications (free — no
/// Cloud Functions / FCM server). FCM token logic stays in [PushService];
/// this handles immediate local alerts + the daily symptom reminder.
class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String _channelId = 'diabetica_default';
  static const String _channelName = 'Diabetica';
  static const String _channelDesc =
      'Diabetica health alerts and reminders';
  static const int _dailyReminderId = 1001;

  static bool _ready = false;

  static const AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
    _channelId,
    _channelName,
    channelDescription: _channelDesc,
    importance: Importance.high,
    priority: Priority.high,
    icon: '@mipmap/ic_launcher',
  );

  static const NotificationDetails _details =
      NotificationDetails(android: _androidDetails);

  /// Initialize the plugin, channel, timezone DB and request the Android 13+
  /// runtime permission. Safe to call once at startup.
  static Future<void> init() async {
    if (kIsWeb) return;
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(initSettings);

    final android =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDesc,
        importance: Importance.high,
      ),
    );
    await android?.requestNotificationsPermission();

    // Timezone — needed for zonedSchedule daily repeats.
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (e) {
      if (kDebugMode) debugPrint('Timezone resolve failed: $e');
    }

    _ready = true;
  }

  /// Show an immediate notification. No-op on web / before init.
  static Future<void> show({required String title, required String body}) async {
    if (kIsWeb || !_ready) return;
    final id = DateTime.now().millisecondsSinceEpoch.remainder(100000);
    try {
      await _plugin.show(id, title, body, _details);
    } catch (e) {
      if (kDebugMode) debugPrint('Local notification failed: $e');
    }
  }

  /// Schedule a repeating daily reminder at [hour]:[minute] (device local time).
  /// Repeats every day (matchDateTimeComponents.time) even if the app is closed.
  static Future<void> scheduleDailySymptomReminder(
      {int hour = 9, int minute = 0}) async {
    if (kIsWeb || !_ready) return;
    try {
      await _plugin.zonedSchedule(
        _dailyReminderId,
        'Daily check-in',
        "Log today's symptoms to keep your health record up to date.",
        _nextInstanceOf(hour, minute),
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Schedule daily reminder failed: $e');
    }
  }

  static Future<void> cancelDailyReminder() async {
    if (kIsWeb) return;
    try {
      await _plugin.cancel(_dailyReminderId);
    } catch (_) {}
  }

  static tz.TZDateTime _nextInstanceOf(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
