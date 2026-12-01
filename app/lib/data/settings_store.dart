import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import 'models.dart';

@immutable
class AppSettings {
  const AppSettings({
    this.onboarded = false,
    this.lang = Lang.bn,
    this.themeMode = ThemeMode.system,
    this.homeAreaId,
    this.followed = const [],
    this.extraSlots = 0,
    this.alerts = defaultAlerts,
    this.diaryUnlockedUntil,
    this.lastReportAt = const {},
  });

  static const defaultAlerts = {AlertKind.gasBack, AlertKind.notice};

  final bool onboarded;
  final Lang lang;
  final ThemeMode themeMode;
  final String? homeAreaId;

  /// Followed areas, home area first.
  final List<String> followed;
  final int extraSlots;
  final Set<AlertKind> alerts;
  final DateTime? diaryUnlockedUntil;
  final Map<Utility, DateTime> lastReportAt;

  int get maxFollow => AppConfig.freeFollowSlots + extraSlots;
  bool get canFollowMore => followed.length < maxFollow;
  bool get canUnlockSlot => extraSlots < AppConfig.maxExtraSlots;
  bool isFollowing(String areaId) => followed.contains(areaId);
  bool diaryUnlockedAt(DateTime now) => diaryUnlockedUntil != null && now.isBefore(diaryUnlockedUntil!);

  /// Time left before this person may report [u] again (zero when allowed).
  Duration cooldownLeft(Utility u, DateTime now) {
    final last = lastReportAt[u];
    if (last == null) return Duration.zero;
    final left = AppConfig.reportCooldown - now.difference(last);
    return left.isNegative ? Duration.zero : left;
  }

  AppSettings copyWith({
    bool? onboarded,
    Lang? lang,
    ThemeMode? themeMode,
    String? homeAreaId,
    List<String>? followed,
    int? extraSlots,
    Set<AlertKind>? alerts,
    DateTime? diaryUnlockedUntil,
    Map<Utility, DateTime>? lastReportAt,
  }) =>
      AppSettings(
        onboarded: onboarded ?? this.onboarded,
        lang: lang ?? this.lang,
        themeMode: themeMode ?? this.themeMode,
        homeAreaId: homeAreaId ?? this.homeAreaId,
        followed: followed ?? this.followed,
        extraSlots: extraSlots ?? this.extraSlots,
        alerts: alerts ?? this.alerts,
        diaryUnlockedUntil: diaryUnlockedUntil ?? this.diaryUnlockedUntil,
        lastReportAt: lastReportAt ?? this.lastReportAt,
      );
}

/// Reads and writes [AppSettings] in SharedPreferences. Every value read back
/// is validated, so a corrupted or tampered file can't crash the app.
class SettingsStore {
  SettingsStore(this._prefs);
  final SharedPreferences _prefs;

  static const _kOnboarded = 'onboarded';
  static const _kLang = 'lang';
  static const _kTheme = 'theme';
  static const _kHome = 'home_area';
  static const _kFollowed = 'followed';
  static const _kExtraSlots = 'extra_slots';
  static const _kAlerts = 'alerts';
  static const _kDiaryUnlock = 'diary_unlock_until';
  static const _kLastReport = 'last_report_at';
  static const _kSubscribedTopics = 'subscribed_topics';

  AppSettings load({required bool Function(String) isKnownArea}) {
    final home = _prefs.getString(_kHome);
    final validHome = home != null && isKnownArea(home) ? home : null;

    final followed = <String>[];
    for (final id in _prefs.getStringList(_kFollowed) ?? const <String>[]) {
      if (isKnownArea(id) && !followed.contains(id)) followed.add(id);
    }
    if (validHome != null) {
      followed
        ..remove(validHome)
        ..insert(0, validHome);
    }

    final extra = (_prefs.getInt(_kExtraSlots) ?? 0).clamp(0, AppConfig.maxExtraSlots);
    final maxFollow = AppConfig.freeFollowSlots + extra;

    final storedAlerts = _prefs.getStringList(_kAlerts);
    final alerts = storedAlerts == null
        ? AppSettings.defaultAlerts
        : {for (final k in AlertKind.values) if (storedAlerts.contains(k.name)) k};

    final unlockMs = _prefs.getInt(_kDiaryUnlock);

    final lastReport = <Utility, DateTime>{};
    final rawLast = _prefs.getString(_kLastReport);
    if (rawLast != null) {
      try {
        final decoded = jsonDecode(rawLast);
        if (decoded is Map) {
          for (final u in Utility.values) {
            final v = decoded[u.name];
            if (v is int) lastReport[u] = DateTime.fromMillisecondsSinceEpoch(v);
          }
        }
      } on FormatException {
        // Ignore a corrupted value; it only affects the local cooldown hint.
      }
    }

    return AppSettings(
      onboarded: (_prefs.getBool(_kOnboarded) ?? false) && validHome != null,
      lang: Lang.parse(_prefs.getString(_kLang)),
      themeMode: switch (_prefs.getString(_kTheme)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      homeAreaId: validHome,
      followed: followed.take(maxFollow).toList(),
      extraSlots: extra,
      alerts: alerts,
      diaryUnlockedUntil: unlockMs == null ? null : DateTime.fromMillisecondsSinceEpoch(unlockMs),
      lastReportAt: lastReport,
    );
  }

  Future<void> save(AppSettings s) async {
    await Future.wait([
      _prefs.setBool(_kOnboarded, s.onboarded),
      _prefs.setString(_kLang, s.lang.name),
      _prefs.setString(_kTheme, s.themeMode.name),
      if (s.homeAreaId != null) _prefs.setString(_kHome, s.homeAreaId!) else _prefs.remove(_kHome),
      _prefs.setStringList(_kFollowed, s.followed),
      _prefs.setInt(_kExtraSlots, s.extraSlots),
      _prefs.setStringList(_kAlerts, [for (final k in s.alerts) k.name]),
      if (s.diaryUnlockedUntil != null)
        _prefs.setInt(_kDiaryUnlock, s.diaryUnlockedUntil!.millisecondsSinceEpoch)
      else
        _prefs.remove(_kDiaryUnlock),
      _prefs.setString(_kLastReport, jsonEncode({for (final e in s.lastReportAt.entries) e.key.name: e.value.millisecondsSinceEpoch})),
    ]);
  }

  Set<String> get subscribedTopics => (_prefs.getStringList(_kSubscribedTopics) ?? const <String>[]).toSet();
  Future<void> setSubscribedTopics(Set<String> topics) => _prefs.setStringList(_kSubscribedTopics, topics.toList()..sort());
}
