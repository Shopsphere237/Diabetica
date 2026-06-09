import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Firebase Cloud Messaging (push notifications) handling.
class PushService {
  static final FirebaseMessaging _fm = FirebaseMessaging.instance;

  /// Called once at app startup. Requests permission and wires up handlers.
  static Future<void> init() async {
    // Web FCM needs a service worker + VAPID key not wired up here; skip so the
    // app still boots on Chrome. Native (Android) keeps full push handling.
    if (kIsWeb) return;

    await _fm.requestPermission(alert: true, badge: true, sound: true);

    // Foreground messages — log; the in-app Notifications screen reads Firestore.
    FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
      debugPrint('FCM foreground: ${msg.notification?.title} — '
          '${msg.notification?.body}');
    });
  }

  /// Save this device's FCM token under the user's doc. Call after login/signup.
  static Future<void> registerTokenForCurrentUser() async {
    if (kIsWeb) return; // no service worker / VAPID key wired up for web FCM
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final token = await _fm.getToken();
      if (token == null) return;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set({'fcm_token': token}, SetOptions(merge: true));
    } catch (e) {
      debugPrint('FCM token register failed: $e');
    }
  }
}
