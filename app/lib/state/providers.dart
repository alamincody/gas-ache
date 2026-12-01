import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import '../core/strings.dart';
import '../data/admin_service.dart';
import '../data/ads_service.dart';
import '../data/alerts_service.dart';
import '../data/areas.dart';
import '../data/diary_store.dart';
import '../data/history_logic.dart';
import '../data/models.dart';
import '../data/report_service.dart';
import '../data/settings_store.dart';
import '../data/status_repository.dart';
import '../data/topics.dart';
import '../data/widget_bridge.dart';

// ---------------------------------------------------------------------------
// Overridden in main() (and in tests).

final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('prefsProvider'));
final catalogProvider = Provider<AreaCatalog>((ref) => throw UnimplementedError('catalogProvider'));

/// False when Firebase isn't configured yet (placeholder options) or failed to start.
final firebaseReadyProvider = Provider<bool>((ref) => false);

// ---------------------------------------------------------------------------
// Services

final settingsStoreProvider = Provider<SettingsStore>((ref) => SettingsStore(ref.watch(prefsProvider)));
final diaryStoreProvider = Provider<DiaryStore>((ref) => DiaryStore(ref.watch(prefsProvider)));

final functionsProvider = Provider<FirebaseFunctions>(
  (ref) => FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion),
);

final statusRepositoryProvider = Provider<StatusRepository>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return const OfflineStatusRepository();
  return FirestoreStatusRepository(FirebaseFirestore.instance);
});

final reportServiceProvider = Provider<ReportService>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return const UnavailableReportService();
  return FunctionsReportService(ref.watch(functionsProvider), FirebaseAuth.instance);
});

final adminServiceProvider = Provider<AdminService>(
  (ref) => AdminService(ref.watch(functionsProvider), FirebaseAuth.instance),
);

final alertsServiceProvider = Provider<AlertsService?>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return null;
  return AlertsService(FirebaseMessaging.instance, ref.watch(settingsStoreProvider));
});

final adsServiceProvider = Provider<AdsService>((ref) => AdsService());

final isAdminProvider = StreamProvider<bool>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return Stream.value(false);
  return adminClaimStream(FirebaseAuth.instance);
});

// ---------------------------------------------------------------------------
// Settings

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(settingsStoreProvider).load(isKnownArea: ref.watch(catalogProvider).contains);

  Future<void> _set(AppSettings next) async {
    state = next;
    await ref.read(settingsStoreProvider).save(next);
  }

  /// Re-reads settings written by the widget's background isolate.
  Future<void> reload() async {
    await ref.read(prefsProvider).reload();
    state = ref.read(settingsStoreProvider).load(isKnownArea: ref.read(catalogProvider).contains);
  }

  Future<void> setLang(Lang lang) => _set(state.copyWith(lang: lang));
  Future<void> setTheme(ThemeMode mode) => _set(state.copyWith(themeMode: mode));

  Future<void> setHome(String areaId) {
    if (!ref.read(catalogProvider).contains(areaId)) return Future.value();
    final followed = [areaId, ...state.followed.where((a) => a != areaId)];
    return _set(state.copyWith(homeAreaId: areaId, followed: followed.take(state.maxFollow).toList()));
  }

  /// Returns false when the follow limit is reached.
  Future<bool> follow(String areaId) async {
    if (state.isFollowing(areaId)) return true;
    if (!state.canFollowMore || !ref.read(catalogProvider).contains(areaId)) return false;
    await _set(state.copyWith(followed: [...state.followed, areaId]));
    return true;
  }

  Future<void> unfollow(String areaId) {
    if (areaId == state.homeAreaId) return Future.value();
    return _set(state.copyWith(followed: state.followed.where((a) => a != areaId).toList()));
  }

  Future<void> setAlert(AlertKind kind, bool on) =>
      _set(state.copyWith(alerts: on ? {...state.alerts, kind} : ({...state.alerts}..remove(kind))));

  Future<void> addExtraSlot() {
    if (!state.canUnlockSlot) return Future.value();
    return _set(state.copyWith(extraSlots: state.extraSlots + 1));
  }

  Future<void> unlockDiary(DateTime now) => _set(state.copyWith(diaryUnlockedUntil: now.add(AppConfig.diaryUnlockDuration)));

  Future<void> markReported(Utility u, DateTime at) => _set(state.copyWith(lastReportAt: {...state.lastReportAt, u: at}));

  Future<void> completeOnboarding() => _set(state.copyWith(onboarded: true));
}

final langProvider = Provider<Lang>((ref) => ref.watch(settingsProvider.select((s) => s.lang)));
final stringsProvider = Provider<S>((ref) => S.forLang(ref.watch(langProvider)));

// ---------------------------------------------------------------------------
// Live data

/// Source of the current time; overridden in tests.
final timeSourceProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Ticks every minute so "5 min ago" labels and freshness stay current.
final clockProvider = StreamProvider<DateTime>((ref) async* {
  final time = ref.watch(timeSourceProvider);
  yield time();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => time());
});

DateTime nowFrom(Ref ref) => ref.watch(clockProvider).value ?? ref.read(timeSourceProvider)();

/// The same, for widgets.
DateTime watchNow(WidgetRef ref) => ref.watch(clockProvider).value ?? ref.read(timeSourceProvider)();

final areaStatusProvider = StreamProvider.family<AreaStatus, String>(
  (ref, areaId) => ref.watch(statusRepositoryProvider).watchArea(areaId),
);

final allStatusesProvider = StreamProvider<Map<String, AreaStatus>>(
  (ref) => ref.watch(statusRepositoryProvider).watchAll(),
);

final areaHistoryProvider = StreamProvider.family<List<HourBucket>, String>((ref, areaId) {
  final since = DateTime.now().subtract(const Duration(hours: 25));
  return ref.watch(statusRepositoryProvider).watchHistory(areaId, since);
});

final timelineProvider = Provider.family<List<HourSlot>?, ({String areaId, Utility utility})>((ref, args) {
  final buckets = ref.watch(areaHistoryProvider(args.areaId)).value;
  if (buckets == null) return null;
  return last24Hours(buckets, args.utility, nowFrom(ref));
});

/// null = all notices; otherwise notices for followed areas.
final noticesProvider = StreamProvider.family<List<Notice>, bool>((ref, mineOnly) {
  final repo = ref.watch(statusRepositoryProvider);
  if (!mineOnly) return repo.watchNotices();
  final followed = ref.watch(settingsProvider.select((s) => s.followed));
  return repo.watchNotices(areaIds: followed);
});

final noticesForAreaProvider = Provider.family<List<Notice>, String>((ref, areaId) {
  final all = ref.watch(noticesProvider(true)).value ?? const <Notice>[];
  return all.where((n) => n.areaIds.contains(areaId)).toList();
});

final sponsorProvider = StreamProvider.family<Sponsor?, String>(
  (ref, id) => ref.watch(statusRepositoryProvider).watchSponsor(id),
);

// ---------------------------------------------------------------------------
// Diary

final diaryProvider = AsyncNotifierProvider<DiaryController, List<DiaryEvent>>(DiaryController.new);

class DiaryController extends AsyncNotifier<List<DiaryEvent>> {
  @override
  Future<List<DiaryEvent>> build() => ref.watch(diaryStoreProvider).load();

  Future<void> add(DiaryEvent e) async {
    state = AsyncData(await ref.read(diaryStoreProvider).add(e));
  }

  Future<void> refresh() async {
    state = AsyncData(await ref.read(diaryStoreProvider).load());
  }
}

// ---------------------------------------------------------------------------
// Side effects that follow settings

/// Keeps FCM topic subscriptions matching language, followed areas and toggles.
final topicSyncProvider = Provider<void>((ref) {
  final service = ref.watch(alertsServiceProvider);
  if (service == null) return;
  final s = ref.watch(settingsProvider);
  if (!s.onboarded) return;
  unawaited(service.sync(desiredTopics(lang: s.lang, followedAreaIds: s.followed, enabled: s.alerts)));
});

/// Keeps the Android home-screen widget showing the home area's gas status.
final widgetSyncProvider = Provider<void>((ref) {
  if (!WidgetBridge.supported) return;
  final settings = ref.watch(settingsProvider);
  final home = settings.homeAreaId;
  final s = ref.watch(stringsProvider);
  final now = nowFrom(ref);
  final catalog = ref.watch(catalogProvider);
  final gas = home == null ? null : ref.watch(areaStatusProvider(home)).value?.gas;
  unawaited(WidgetBridge.publish(
    s: s,
    areaName: home == null ? null : catalog.nameOf(home, settings.lang),
    gas: gas,
    now: now,
  ));
});

// ---------------------------------------------------------------------------
// Fallbacks used before Firebase is configured, so the UI still runs.

class OfflineStatusRepository implements StatusRepository {
  const OfflineStatusRepository();
  @override
  Stream<AreaStatus> watchArea(String areaId) => Stream.value(AreaStatus.empty(areaId));
  @override
  Stream<Map<String, AreaStatus>> watchAll() => Stream.value(const {});
  @override
  Stream<List<HourBucket>> watchHistory(String areaId, DateTime since) => Stream.value(const []);
  @override
  Stream<List<Notice>> watchNotices({List<String>? areaIds}) => Stream.value(const []);
  @override
  Stream<Sponsor?> watchSponsor(String sponsorId) => Stream.value(null);
}

class UnavailableReportService implements ReportService {
  const UnavailableReportService();
  @override
  Future<ReportOutcome> submit({required String areaId, required Utility utility, required ReportState state}) async =>
      const ReportFailure(ReportFailureKind.generic);
}
