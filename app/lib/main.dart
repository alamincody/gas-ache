import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/areas.dart';
import 'data/firebase_setup.dart';
import 'data/widget_bridge.dart';
import 'state/providers.dart';

/// Push messages that arrive while the app is closed are shown by the system;
/// nothing else needs to run, but the handler must exist and be top-level.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Noto Sans Bengali'], text);
  });

  final results = await Future.wait<Object>([
    SharedPreferences.getInstance(),
    AreaCatalog.load(),
  ]);
  final prefs = results[0] as SharedPreferences;
  final catalog = results[1] as AreaCatalog;

  var firebaseReady = false;
  try {
    firebaseReady = await initFirebase();
    if (firebaseReady) {
      FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
      // Anonymous sign-in: no personal data, but lets the server rate-limit.
      if (FirebaseAuth.instance.currentUser == null) {
        unawaited(FirebaseAuth.instance.signInAnonymously().then((_) {}, onError: (Object e) {
          debugPrint('Anonymous sign-in failed (will retry on report): $e');
        }));
      }
    }
  } catch (e) {
    debugPrint('Firebase start failed: $e');
    firebaseReady = false;
  }

  if (WidgetBridge.supported) {
    unawaited(HomeWidget.registerInteractivityCallback(widgetBackgroundCallback).then((_) {}, onError: (Object e) {
      debugPrint('Widget callback registration failed: $e');
    }));
  }

  final container = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      catalogProvider.overrideWithValue(catalog),
      firebaseReadyProvider.overrideWithValue(firebaseReady),
    ],
  );

  runApp(UncontrolledProviderScope(container: container, child: const GasAcheApp()));

  // Ads (and the consent form where required) start after the first frame.
  if (firebaseReady) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(container.read(adsServiceProvider).initialize());
    });
  }
}
