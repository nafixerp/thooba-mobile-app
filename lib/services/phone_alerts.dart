import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/api_client.dart';

/// Phone notifications through Firebase: gold rate, due dates, payments,
/// birthdays and anniversaries.
///
/// The server pushes them. When the app is closed or in the background,
/// Android shows them by itself; while the app is open, Firebase hands them
/// to us and we show them here.
class PhoneAlerts {
  static final _local = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static StreamSubscription<RemoteMessage>? _onMessage;
  static StreamSubscription<String>? _onToken;

  /// The topic the server sends gold rate updates to.
  static const _rateTopic = 'gold_rate';

  /// Must match the channel the server names in each push.
  static const _channel = AndroidNotificationChannel(
    'isr_gold',
    'Thooba alerts',
    description: 'Gold rate, due dates, payments and wishes',
    importance: Importance.high,
  );

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> _init() async {
    if (_ready) return;
    await Firebase.initializeApp();
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_notify'),
      ),
    );
    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);
    _ready = true;
  }

  /// After login, and on every app start while logged in.
  static Future<void> start({required bool customer}) async {
    if (!_supported) return;
    try {
      await _init();
      final fcm = FirebaseMessaging.instance;
      await fcm.requestPermission();

      final token = await fcm.getToken();
      if (token != null) await _saveToken(token);
      await _onToken?.cancel();
      _onToken = fcm.onTokenRefresh.listen(_saveToken);

      if (customer) {
        await fcm.subscribeToTopic(_rateTopic);
      } else {
        await fcm.unsubscribeFromTopic(_rateTopic);
      }

      await _onMessage?.cancel();
      _onMessage = FirebaseMessaging.onMessage.listen(_showWhileOpen);
    } catch (e) {
      debugPrint('Phone alerts could not start: $e');
    }
  }

  /// On logout: this phone stops getting the old account's notifications.
  static Future<void> stop() async {
    if (!_supported || !_ready) return;
    try {
      await _onMessage?.cancel();
      await _onToken?.cancel();
      _onMessage = null;
      _onToken = null;
      await FirebaseMessaging.instance.unsubscribeFromTopic(_rateTopic);
      // A fresh token next time, so the server's old one stops working.
      await FirebaseMessaging.instance.deleteToken();
    } catch (e) {
      debugPrint('Phone alerts could not stop: $e');
    }
  }

  static Future<void> _saveToken(String token) async {
    try {
      await ApiClient.instance.post('/fcm-token', body: {'fcm_token': token});
    } catch (e) {
      debugPrint('Could not save the push token: $e');
    }
  }

  static Future<void> _showWhileOpen(RemoteMessage m) async {
    final n = m.notification;
    if (n == null) return;
    final body = n.body ?? '';
    await _local.show(
      id: m.hashCode & 0x7fffffff,
      title: n.title ?? 'Thooba',
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(body),
        ),
      ),
    );
  }
}
