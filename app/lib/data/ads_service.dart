import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/config.dart';

/// Rewarded ads only. Consent is gathered first with Google's UMP form, which
/// appears only where the law requires it (for example the EEA and UK).
class AdsService {
  bool _ready = false;
  Future<void>? _init;

  Future<void> initialize() => _init ??= _initialize();

  Future<void> _initialize() async {
    try {
      await _gatherConsent();
      if (await ConsentInformation.instance.canRequestAds()) {
        await MobileAds.instance.initialize();
        _ready = true;
      }
    } catch (e) {
      debugPrint('Ads init failed: $e');
    }
  }

  Future<void> _gatherConsent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () {
        // Works whether the plugin returns void or a Future here.
        unawaited(Future<void>.sync(() => ConsentForm.loadAndShowConsentFormIfRequired((FormError? error) {
              if (!done.isCompleted) done.complete();
            })).catchError((Object _) {
          if (!done.isCompleted) done.complete();
        }));
      },
      (FormError error) {
        if (!done.isCompleted) done.complete();
      },
    );
    return done.future.timeout(const Duration(seconds: 15), onTimeout: () {});
  }

  /// Loads and shows one rewarded ad. Completes with true only if the person
  /// watched long enough to earn the reward.
  Future<bool> showRewarded() async {
    await initialize();
    if (!_ready) return false;
    final unitId = AppConfig.rewardedAdUnitId;
    if (unitId.isEmpty) return false;

    final loaded = Completer<RewardedAd?>();
    await RewardedAd.load(
      adUnitId: unitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => loaded.complete(ad),
        onAdFailedToLoad: (error) => loaded.complete(null),
      ),
    );
    final ad = await loaded.future.timeout(const Duration(seconds: 20), onTimeout: () => null);
    if (ad == null) return false;

    final finished = Completer<bool>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!finished.isCompleted) finished.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!finished.isCompleted) finished.complete(false);
      },
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    return finished.future;
  }
}
