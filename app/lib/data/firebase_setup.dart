import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// True while lib/firebase_options.dart is still the placeholder.
bool get firebaseConfigured => DefaultFirebaseOptions.currentPlatform.projectId != 'replace-me';

/// Initialises Firebase and App Check. Safe to call from any isolate, more than once.
Future<bool> initFirebase() async {
  if (!firebaseConfigured) return false;
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    }
  } on FirebaseException catch (e) {
    if (e.code != 'duplicate-app') rethrow;
  }
  // Release builds prove they are the genuine app (Play Integrity / App Attest).
  // Debug builds print a debug token to register in the Firebase console.
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kReleaseMode ? const AndroidPlayIntegrityProvider() : const AndroidDebugProvider(),
    providerApple: kReleaseMode ? const AppleAppAttestWithDeviceCheckFallbackProvider() : const AppleDebugProvider(),
  );
  return true;
}
