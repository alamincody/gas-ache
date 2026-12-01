import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gas_ache/app.dart';
import 'package:gas_ache/data/areas.dart';
import 'package:gas_ache/data/models.dart';
import 'package:gas_ache/data/report_service.dart';
import 'package:gas_ache/data/status_repository.dart';
import 'package:gas_ache/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime(2026, 12, 1, 22, 0);

class FakeRepo implements StatusRepository {
  FakeRepo(this.statuses, {this.notices = const []});
  final Map<String, AreaStatus> statuses;
  final List<Notice> notices;

  @override
  Stream<AreaStatus> watchArea(String areaId) => Stream.value(statuses[areaId] ?? AreaStatus.empty(areaId));
  @override
  Stream<Map<String, AreaStatus>> watchAll() => Stream.value(statuses);
  @override
  Stream<List<HourBucket>> watchHistory(String areaId, DateTime since) => Stream.value(const []);
  @override
  Stream<List<Notice>> watchNotices({List<String>? areaIds}) =>
      Stream.value(areaIds == null ? notices : notices.where((n) => n.areaIds.any(areaIds.contains)).toList());
  @override
  Stream<Sponsor?> watchSponsor(String sponsorId) => Stream.value(null);
}

class FakeReports implements ReportService {
  final calls = <(String, Utility, ReportState)>[];
  ReportOutcome next = const ReportSuccess(UtilityStatus.empty);

  @override
  Future<ReportOutcome> submit({required String areaId, required Utility utility, required ReportState state}) async {
    calls.add((areaId, utility, state));
    return next;
  }
}

UtilityStatus st(ReportState s, {int confirmations = 3, Duration ago = const Duration(minutes: 5)}) => UtilityStatus(
      state: s,
      confirmations: confirmations,
      reporters: confirmations,
      confirmed: confirmations >= 3,
      lastReportAt: now.subtract(ago),
    );

Future<FakeReports> pumpApp(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  Map<String, AreaStatus> statuses = const {},
  List<Notice> notices = const [],
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final catalog = AreaCatalog.parse(File('assets/areas.json').readAsStringSync());
  final reports = FakeReports();
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(sp),
        catalogProvider.overrideWithValue(catalog),
        statusRepositoryProvider.overrideWithValue(FakeRepo(statuses, notices: notices)),
        reportServiceProvider.overrideWithValue(reports),
        timeSourceProvider.overrideWithValue(() => now),
      ],
      child: const GasAcheApp(),
    ),
  );
  await tester.pumpAndSettle();
  return reports;
}

const onboardedEn = <String, Object>{
  'onboarded': true,
  'lang': 'en',
  'home_area': 'mirpur-10',
  'followed': ['mirpur-10', 'uttara'],
};

void main() {
  testWidgets('onboarding: language, home area, alerts, then home', (tester) async {
    await pumpApp(tester);
    expect(find.text('Gas Ache?'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Which area do you live in?'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'pallabi');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pallabi'));
    await tester.pumpAndSettle();
    expect(find.text("We'll tell you the moment gas is back"), findsOneWidget);

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Your areas'), findsOneWidget);
    expect(find.text('Pallabi'), findsWidgets);
    expect(find.text('Home'), findsWidgets);
  });

  testWidgets('home shows live status with confirmations, stale data as unknown', (tester) async {
    await pumpApp(tester, prefs: onboardedEn, statuses: {
      'mirpur-10': AreaStatus(areaId: 'mirpur-10', gas: st(ReportState.nai, confirmations: 4), power: st(ReportState.ache, confirmations: 1)),
      'uttara': AreaStatus(areaId: 'uttara', gas: st(ReportState.ache, ago: const Duration(hours: 5)), power: UtilityStatus.empty),
    });
    expect(find.text('No gas'), findsOneWidget);
    expect(find.text('4 people confirmed'), findsOneWidget);
    expect(find.text('Power is on'), findsOneWidget);
    expect(find.text('1 report · not confirmed yet'), findsOneWidget);
    // Uttara's report is 5 hours old, so both tiles say there is no recent data.
    expect(find.text('No recent reports'), findsNWidgets(2));
  });

  testWidgets('reporting sends the right report, closes the sheet and starts the cooldown', (tester) async {
    final reports = await pumpApp(tester, prefs: onboardedEn);
    await tester.tap(find.text('Report what you see'));
    await tester.pumpAndSettle();
    expect(find.text("What's it like in Mirpur 10 right now?"), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('No gas'));
    await tester.pumpAndSettle();
    expect(reports.calls, [('mirpur-10', Utility.gas, ReportState.nai)]);
    expect(find.text('Thanks! Your report helps your neighbours.'), findsOneWidget);

    // A second gas report inside 10 minutes is blocked locally.
    await tester.tap(find.text('Report what you see'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You can report again in'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Gas is on'));
    await tester.pumpAndSettle();
    expect(reports.calls, hasLength(1));
  });

  testWidgets('a server cooldown is shown, not a crash', (tester) async {
    final reports = await pumpApp(tester, prefs: onboardedEn);
    reports.next = const ReportCooldown(Duration(minutes: 7));
    await tester.tap(find.text('Report what you see'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Power cut'));
    await tester.pumpAndSettle();
    expect(find.text('You can report again in 7 min'), findsWidgets);
  });

  testWidgets('board lists every zone and filters by search', (tester) async {
    await pumpApp(tester, prefs: onboardedEn, statuses: {
      'banani': AreaStatus(areaId: 'banani', gas: st(ReportState.low), power: UtilityStatus.empty),
    });
    await tester.tap(find.text('Dhaka'));
    await tester.pumpAndSettle();
    expect(find.text('Dhaka now'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'banani');
    await tester.pumpAndSettle();
    expect(find.text('Banani'), findsOneWidget);
    expect(find.text('Low'), findsWidgets);
    expect(find.text('Mirpur 1'), findsNothing);
  });

  testWidgets('diary shows the empty state and progress', (tester) async {
    await pumpApp(tester, prefs: onboardedEn);
    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();
    expect(find.text('Your gas pattern will show up here'), findsOneWidget);
    expect(find.text('0 of 5 days collected'), findsOneWidget);
    expect(find.text('Your diary stays on this phone.'), findsOneWidget);
  });

  testWidgets('notices show source link and the not-affiliated note', (tester) async {
    await pumpApp(tester, prefs: onboardedEn, notices: [
      Notice(
        id: 'n1',
        source: NoticeSource.titas,
        utility: Utility.gas,
        areaIds: const ['mirpur-10'],
        startsAt: now.add(const Duration(hours: 2)),
        endsAt: now.add(const Duration(hours: 10)),
        summaryBn: 'গ্যাস বন্ধ থাকবে',
        summaryEn: 'Gas off for pipeline repair',
        sourceUrl: 'https://titasgas.org.bd/n1',
        createdAt: now,
      ),
    ]);
    await tester.tap(find.text('Notices'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not affiliated with Titas'), findsOneWidget);
    expect(find.text('Gas off for pipeline repair'), findsWidgets);
    expect(find.text('View original notice'), findsWidgets);
    expect(find.text('Upcoming'), findsWidgets);
  });

  testWidgets('Bangla is the default language', (tester) async {
    await pumpApp(tester, prefs: {...onboardedEn, 'lang': 'bn'});
    expect(find.text('আপনার এলাকা'), findsOneWidget);
    expect(find.text('মিরপুর ১০'), findsWidgets);
  });

  testWidgets('settings change language and alerts', (tester) async {
    await pumpApp(tester, prefs: onboardedEn);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gas goes out'));
    await tester.pumpAndSettle();
    final sp = await SharedPreferences.getInstance();
    expect(sp.getStringList('alerts'), contains('gasGone'));
    await tester.tap(find.text('বাংলা'));
    await tester.pumpAndSettle();
    expect(find.text('সেটিংস'), findsOneWidget);
  });

  group('every screen renders without overflow', () {
    final busy = {
      'mirpur-10': AreaStatus(areaId: 'mirpur-10', gas: st(ReportState.low, confirmations: 2), power: st(ReportState.nai, confirmations: 12)),
      'uttara': AreaStatus(areaId: 'uttara', gas: st(ReportState.nai), power: st(ReportState.ache)),
    };
    final notice = Notice(
      id: 'n1',
      source: NoticeSource.titas,
      utility: Utility.gas,
      areaIds: const ['mirpur-10', 'uttara', 'pallabi', 'mirpur-1', 'mirpur-2', 'kazipara'],
      startsAt: now.subtract(const Duration(hours: 1)),
      endsAt: now.add(const Duration(days: 2)),
      summaryBn: 'জরুরি পাইপলাইন মেরামতের জন্য সকাল ১০টা থেকে রাত ৮টা পর্যন্ত গ্যাস সরবরাহ বন্ধ থাকবে। পার্শ্ববর্তী এলাকায় গ্যাসের চাপ কম থাকতে পারে।',
      summaryEn: 'Gas supply will be off from 10 am to 8 pm for emergency pipeline repair. Nearby areas may have low pressure.',
      sourceUrl: 'https://titasgas.org.bd/notice/1',
      createdAt: now,
    );

    Future<void> walk(WidgetTester tester, String lang) async {
      await pumpApp(tester, prefs: {...onboardedEn, 'lang': lang}, statuses: busy, notices: [notice]);
      final bn = lang == 'bn';
      for (final tab in bn ? ['ঢাকা', 'ডায়েরি', 'নোটিশ', 'হোম'] : ['Dhaka', 'Diary', 'Notices', 'Home']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
      }
      // Report sheet
      await tester.tap(find.text(bn ? 'এখনকার অবস্থা জানান' : 'Report what you see'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 40));
      await tester.pumpAndSettle();
      // Area detail with timeline and notices
      await tester.tap(find.text(bn ? 'উত্তরা' : 'Uttara').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      // Settings
      await tester.tap(find.byTooltip(bn ? 'সেটিংস' : 'Settings'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      // Area picker (follow mode)
      await tester.tap(find.text(bn ? 'এলাকা যোগ করুন' : 'Add area'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -1500));
      await tester.pumpAndSettle();
    }

    testWidgets('in Bangla', (tester) => walk(tester, 'bn'));
    testWidgets('in English', (tester) => walk(tester, 'en'));
    testWidgets('in Bangla with large text (130%)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await walk(tester, 'bn');
    });
    testWidgets('onboarding in Bangla with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester);
      await tester.tap(find.text('বাংলা'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'পল্লবী');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'পল্লবী'));
      await tester.pumpAndSettle();
      expect(find.text('গ্যাস এলেই জানিয়ে দেব'), findsOneWidget);
    });
  });
}
