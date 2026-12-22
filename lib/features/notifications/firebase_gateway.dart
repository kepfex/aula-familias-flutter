import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';

import '../../core/config/api_config.dart';
import 'push_probe.dart';

class FirebaseGateway implements PushGateway {
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  @override
  Future<void> initialize() async {
    final expected = ApiConfig.firebaseProjectFor(appFlavor);
    // Android obtiene las opciones nativas del JSON de la variante Gradle.
    final app = await Firebase.initializeApp();
    if (app.options.projectId != expected) {
      throw FirebaseException(
        plugin: 'firebase_core',
        code: 'wrong-environment',
        message: 'La configuración Firebase no coincide con la variante.',
      );
    }
  }

  @override
  Future<bool> alreadyAllowed() async {
    final settings = await _messaging.getNotificationSettings();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<bool> allowNotifications() async {
    final settings = await _messaging.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<String?> registrationToken() => _messaging.getToken();

  @override
  Stream<String> get tokens => _messaging.onTokenRefresh;

  @override
  Stream<String> get messages => FirebaseMessaging.onMessage.map((event) {
    final parts = [
      event.notification?.title,
      event.notification?.body,
    ].whereType<String>().where((text) => text.trim().isNotEmpty);
    return parts.isEmpty ? 'Mensaje recibido' : parts.join(' · ');
  });
}
