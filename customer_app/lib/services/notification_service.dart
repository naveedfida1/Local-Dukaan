import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../config/constants.dart';
import 'api_service.dart';

class NotificationService {
  NotificationService._internal();

  static final NotificationService instance = NotificationService._internal();
  factory NotificationService() => instance;

  final StreamController<RemoteMessage> _foregroundController =
      StreamController<RemoteMessage>.broadcast();

  Stream<RemoteMessage> get foregroundMessages => _foregroundController.stream;

  String? _fcmToken;
  String? get fcmToken => _fcmToken;

  bool get _isFirebaseReady => Firebase.apps.isNotEmpty;

  Future<void> initialize() async {
    if (!_isFirebaseReady) {
      debugPrint('NotificationService: Firebase not initialized, skipping FCM setup.');
      return;
    }

    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        messaging.onRegistered.listen(_syncTokenWithBackend);
        await messaging.register();

        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          _foregroundController.add(message);
        });
      }
    } catch (e) {
      debugPrint('Notification initialization skipped: $e');
    }
  }

  Future<void> _syncTokenWithBackend(String token) async {
    _fcmToken = token;
    try {
      await ApiService.instance.post(
        ApiEndpoints.updateFcmToken,
        data: {'fcmToken': token},
      );
    } catch (e) {
      debugPrint('FCM token backend sync skipped (offline): $e');
    }
  }

  void dispose() {
    _foregroundController.close();
  }
}
