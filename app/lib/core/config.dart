import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// App-wide configuration. Values that differ per release are passed with
/// `--dart-define=NAME=value` at build time (see docs/DEPLOY.md).
abstract final class AppConfig {
  /// Region where the Cloud Functions are deployed (Mumbai, closest to Dhaka).
  static const functionsRegion = 'asia-south1';

  /// Support email shown in Settings and on the "Advertise here" card.
  /// Set with --dart-define=SUPPORT_EMAIL=you@example.com. Empty hides it.
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL');

  /// Privacy policy page, served by Firebase Hosting from firebase/public.
  static String get privacyPolicyUrl {
    const override = String.fromEnvironment('PRIVACY_URL');
    if (override.isNotEmpty) return override;
    final projectId = DefaultFirebaseOptions.currentPlatform.projectId;
    return 'https://$projectId.web.app/privacy.html';
  }

  // Google's official test ad units. Real ids come from --dart-define in
  // release builds; test ids never earn money but are always safe to show.
  static const _testRewardedAndroid = 'ca-app-pub-3940256099942544/5224354917';
  static const _testRewardedIos = 'ca-app-pub-3940256099942544/1712485313';

  static String get rewardedAdUnitId {
    if (kIsWeb) return '';
    if (Platform.isAndroid) {
      const id = String.fromEnvironment('ADMOB_REWARDED_ANDROID');
      return id.isEmpty ? _testRewardedAndroid : id;
    }
    if (Platform.isIOS) {
      const id = String.fromEnvironment('ADMOB_REWARDED_IOS');
      return id.isEmpty ? _testRewardedIos : id;
    }
    return '';
  }

  /// Areas a person can follow for free (home area included).
  static const freeFollowSlots = 3;

  /// Extra follow slots unlockable with rewarded ads.
  static const maxExtraSlots = 2;

  /// How long a rewarded ad unlocks the 30-day diary view.
  static const diaryUnlockDuration = Duration(hours: 24);

  /// Must match REPORT_COOLDOWN_MS on the server.
  static const reportCooldown = Duration(minutes: 10);

  /// Status older than this is shown as "No recent reports".
  static const statusFreshFor = Duration(hours: 2);

  /// Must match CONFIRM_THRESHOLD on the server.
  static const confirmThreshold = 3;
}
