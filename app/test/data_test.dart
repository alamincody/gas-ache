import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:gas_ache/data/models.dart';
import 'package:gas_ache/data/parsers.dart';
import 'package:gas_ache/data/report_service.dart';
import 'package:gas_ache/data/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('parsers', () {
    test('area status tolerates junk and wrong types', () {
      final s = parseAreaStatus('x', {
        'gas': {'state': 'nai', 'confirmations': 4, 'reporters': 5, 'confirmed': true, 'lastReportAt': Timestamp.fromMillisecondsSinceEpoch(1000)},
        'power': {'state': 'low', 'confirmations': -3, 'confirmed': 'yes'},
      });
      expect(s.gas.state, ReportState.nai);
      expect(s.gas.confirmations, 4);
      expect(s.gas.lastReportAt, DateTime.fromMillisecondsSinceEpoch(1000));
      expect(s.power.state, isNull, reason: 'power has no "low" state');
      expect(s.power.confirmations, 0);
      expect(s.power.confirmed, isFalse);
      expect(parseAreaStatus('y', null).gas.state, isNull);
      expect(parseAreaStatus('z', {'gas': 'junk'}).gas.state, isNull);
    });

    test('notices need the essentials and never keep unsafe links', () {
      final base = <String, Object?>{
        'provider': 'titas',
        'utility': 'gas',
        'areaIds': ['mirpur-10', 7, null],
        'startsAt': Timestamp.fromMillisecondsSinceEpoch(1000),
        'endsAt': Timestamp.fromMillisecondsSinceEpoch(2000),
        'summaryBn': 'বন্ধ থাকবে',
        'sourceUrl': 'javascript:alert(1)',
      };
      final n = parseNotice('n1', base)!;
      expect(n.areaIds, ['mirpur-10']);
      expect(n.sourceUrl, '');
      expect(n.source, NoticeSource.titas);
      expect(parseNotice('n2', {...base, 'summaryBn': ''}), isNull);
      expect(parseNotice('n3', {...base, 'utility': 'water'}), isNull);
      expect(parseNotice('n4', {...base, 'sourceUrl': 'https://titasgas.org.bd/x'})!.sourceUrl, 'https://titasgas.org.bd/x');
    });

    test('sponsors must be active with a safe link', () {
      final ok = {'active': true, 'titleBn': 'এলপিজি', 'url': 'https://example.com', 'bodyBn': 'x'};
      expect(parseSponsor('lpg', ok)?.titleEn, 'এলপিজি');
      expect(parseSponsor('lpg', {...ok, 'active': false}), isNull);
      expect(parseSponsor('lpg', {...ok, 'url': 'http://example.com'}), isNull);
      expect(parseSponsor('lpg', {...ok, 'url': 'tel:+8801700000000'}), isNotNull);
      expect(parseSponsor('lpg', {...ok, 'url': 'tel:abc'}), isNull);
      expect(parseSponsor('lpg', null), isNull);
    });

    test('url safety', () {
      expect(isSafeHttpsUrl('https://a.com/x'), isTrue);
      expect(isSafeHttpsUrl('https://user:pw@a.com'), isFalse);
      expect(isSafeHttpsUrl('http://a.com'), isFalse);
      expect(isSafeHttpsUrl('intent://a.com'), isFalse);
    });
  });

  group('report errors', () {
    test('map to friendly outcomes', () {
      final c = outcomeForError('resource-exhausted', {'retryAfterSec': 120}) as ReportCooldown;
      expect(c.wait, const Duration(seconds: 120));
      expect((outcomeForError('resource-exhausted', {'retryAfterSec': 999999}) as ReportCooldown).wait, const Duration(minutes: 10));
      expect((outcomeForError('unavailable', null) as ReportFailure).kind, ReportFailureKind.offline);
      expect((outcomeForError('unauthenticated', null) as ReportFailure).kind, ReportFailureKind.verify);
      expect((outcomeForError('internal', null) as ReportFailure).kind, ReportFailureKind.generic);
    });

    test('success payload parses', () {
      final s = parseReportResult({'state': 'ache', 'confirmations': 3, 'reporters': 4, 'confirmed': true, 'lastReportAtMs': 5000});
      expect(s.state, ReportState.ache);
      expect(s.confirmed, isTrue);
      expect(s.lastReportAt, DateTime.fromMillisecondsSinceEpoch(5000));
      expect(parseReportResult('junk').state, isNull);
    });
  });

  group('settings store', () {
    bool known(String id) => const {'mirpur-10', 'uttara', 'pallabi', 'banani', 'gulshan'}.contains(id);

    test('defaults on first run', () async {
      SharedPreferences.setMockInitialValues({});
      final s = SettingsStore(await SharedPreferences.getInstance()).load(isKnownArea: known);
      expect(s.onboarded, isFalse);
      expect(s.lang, Lang.bn);
      expect(s.alerts, AppSettings.defaultAlerts);
      expect(s.followed, isEmpty);
    });

    test('round-trips and sanitises stored values', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = SettingsStore(prefs);
      final at = DateTime(2026, 12, 1, 20);
      await store.save(AppSettings(
        onboarded: true,
        lang: Lang.en,
        themeMode: ThemeMode.dark,
        homeAreaId: 'mirpur-10',
        followed: const ['mirpur-10', 'uttara'],
        alerts: const {AlertKind.gasBack, AlertKind.powerCut},
        lastReportAt: {Utility.gas: at},
      ));
      final s = store.load(isKnownArea: known);
      expect(s.onboarded, isTrue);
      expect(s.lang, Lang.en);
      expect(s.themeMode, ThemeMode.dark);
      expect(s.followed, ['mirpur-10', 'uttara']);
      expect(s.alerts, {AlertKind.gasBack, AlertKind.powerCut});
      expect(s.lastReportAt[Utility.gas], at);
    });

    test('drops unknown areas, duplicates, and extras beyond the limit', () async {
      SharedPreferences.setMockInitialValues({
        'onboarded': true,
        'home_area': 'uttara',
        'followed': ['atlantis', 'mirpur-10', 'mirpur-10', 'pallabi', 'banani', 'gulshan'],
        'extra_slots': 99,
        'last_report_at': '{not json',
      });
      final s = SettingsStore(await SharedPreferences.getInstance()).load(isKnownArea: known);
      expect(s.followed.first, 'uttara');
      expect(s.followed, isNot(contains('atlantis')));
      expect(s.extraSlots, 2);
      expect(s.followed.length, lessThanOrEqualTo(5));
      expect(s.lastReportAt, isEmpty);
    });

    test('onboarding is not complete without a valid home area', () async {
      SharedPreferences.setMockInitialValues({'onboarded': true, 'home_area': 'atlantis'});
      final s = SettingsStore(await SharedPreferences.getInstance()).load(isKnownArea: known);
      expect(s.onboarded, isFalse);
    });

    test('cooldown counts down from the last report', () {
      final now = DateTime(2026, 12, 1, 20, 10);
      final s = AppSettings(lastReportAt: {Utility.gas: DateTime(2026, 12, 1, 20, 4)});
      expect(s.cooldownLeft(Utility.gas, now), const Duration(minutes: 4));
      expect(s.cooldownLeft(Utility.power, now), Duration.zero);
    });
  });
}
