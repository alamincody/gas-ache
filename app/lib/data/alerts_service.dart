import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'settings_store.dart';
import 'topics.dart';

enum AlertPermission { granted, denied, notAsked }

/// Push notification permission and topic subscriptions.
class AlertsService {
  AlertsService(this._messaging, this._store);
  final FirebaseMessaging _messaging;
  final SettingsStore _store;

  Future<void>? _syncing;

  Future<AlertPermission> permission() async {
    final s = await _messaging.getNotificationSettings();
    return _map(s.authorizationStatus);
  }

  Future<AlertPermission> requestPermission() async {
    final s = await _messaging.requestPermission(alert: true, badge: true, sound: true);
    if (!kIsWeb && Platform.isIOS) {
      // Show alerts that arrive while the app is open, too.
      await _messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
    }
    return _map(s.authorizationStatus);
  }

  static AlertPermission _map(AuthorizationStatus s) => switch (s) {
        AuthorizationStatus.authorized || AuthorizationStatus.provisional => AlertPermission.granted,
        AuthorizationStatus.denied => AlertPermission.denied,
        _ => AlertPermission.notAsked,
      };

  /// Brings topic subscriptions in line with [desired]. Safe to call often:
  /// calls are serialised, only differences are sent, and what succeeded is
  /// remembered so a failed call is retried next time.
  Future<void> sync(Set<String> desired) {
    final previous = _syncing ?? Future<void>.value();
    final next = previous.then((_) => _sync(desired)).catchError((Object e) {
      debugPrint('Topic sync failed: $e');
    });
    _syncing = next;
    return next;
  }

  Future<void> _sync(Set<String> desired) async {
    if (!kIsWeb && Platform.isIOS && !await _apnsReady()) return;
    final current = _store.subscribedTopics;
    final diff = diffTopics(current, desired);
    if (diff.isEmpty) return;
    final done = {...current};
    for (final t in diff.unsubscribe) {
      try {
        await _messaging.unsubscribeFromTopic(t);
        done.remove(t);
      } catch (e) {
        debugPrint('Unsubscribe $t failed: $e');
      }
    }
    for (final t in diff.subscribe) {
      try {
        await _messaging.subscribeToTopic(t);
        done.add(t);
      } catch (e) {
        debugPrint('Subscribe $t failed: $e');
      }
    }
    await _store.setSubscribedTopics(done);
  }

  /// On iOS, topic calls fail until the APNs token exists.
  Future<bool> _apnsReady() async {
    for (var i = 0; i < 5; i++) {
      if (await _messaging.getAPNSToken() != null) return true;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    return false;
  }
}
