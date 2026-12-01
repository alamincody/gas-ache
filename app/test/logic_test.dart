import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gas_ache/core/format.dart';
import 'package:gas_ache/data/areas.dart';
import 'package:gas_ache/data/diary_logic.dart';
import 'package:gas_ache/data/history_logic.dart';
import 'package:gas_ache/data/models.dart';
import 'package:gas_ache/data/topics.dart';
import 'package:gas_ache/data/widget_bridge.dart';

DiaryEvent gas(ReportState s, DateTime t) => DiaryEvent(utility: Utility.gas, state: s, at: t);

void main() {
  group('Fmt', () {
    test('Bangla digits', () {
      expect(Fmt.digits('10:05', Lang.bn), '১০:০৫');
      expect(Fmt.digits(42, Lang.en), '42');
    });

    test('clock in both languages', () {
      expect(Fmt.clockMinutes(22 * 60 + 30, Lang.en), '10:30 pm');
      expect(Fmt.clockMinutes(22 * 60 + 30, Lang.bn), 'রাত ১০:৩০');
      expect(Fmt.clockMinutes(0, Lang.en), '12:00 am');
      expect(Fmt.clockMinutes(12 * 60, Lang.en), '12:00 pm');
      expect(Fmt.clockMinutes(7 * 60 + 5, Lang.bn), 'সকাল ৭:০৫');
      expect(Fmt.clockMinutes(-30, Lang.en), '11:30 pm');
    });

    test('relative time', () {
      final now = DateTime(2026, 12, 1, 22);
      expect(Fmt.ago(now.subtract(const Duration(seconds: 20)), now, Lang.en), 'just now');
      expect(Fmt.ago(now.subtract(const Duration(minutes: 5)), now, Lang.bn), '৫ মিনিট আগে');
      expect(Fmt.ago(now.subtract(const Duration(hours: 3)), now, Lang.en), '3 h ago');
      expect(Fmt.ago(now.subtract(const Duration(days: 1)), now, Lang.en), '1 day ago');
    });

    test('date parts', () {
      final t = DateTime(2026, 12, 1);
      expect(Fmt.dayMonth(t, Lang.en), '1 Dec');
      expect(Fmt.dayMonth(t, Lang.bn), '১ ডিসেম্বর');
      expect(Fmt.weekday(t, Lang.en), 'Tue');
    });
  });

  group('UtilityStatus.displayAt', () {
    final now = DateTime(2026, 12, 1, 22);
    test('fresh status shows its state, stale shows unknown', () {
      final fresh = UtilityStatus(state: ReportState.nai, confirmations: 3, reporters: 3, confirmed: true, lastReportAt: now.subtract(const Duration(minutes: 30)));
      final stale = UtilityStatus(state: ReportState.nai, confirmations: 3, reporters: 3, confirmed: true, lastReportAt: now.subtract(const Duration(hours: 3)));
      expect(fresh.displayAt(now, const Duration(hours: 2)), DisplayState.nai);
      expect(stale.displayAt(now, const Duration(hours: 2)), DisplayState.unknown);
      expect(UtilityStatus.empty.displayAt(now, const Duration(hours: 2)), DisplayState.unknown);
    });
  });

  group('gas diary', () {
    final now = DateTime(2026, 12, 8, 12);

    List<DiaryEvent> nights(List<(int day, int hour, int minute)> returns) => [
          for (final (d, h, m) in returns) ...[
            gas(ReportState.nai, DateTime(2026, 12, d, 9)),
            gas(ReportState.ache, DateTime(2026, 12, d, h, m)),
          ],
        ];

    test('no pattern before 5 days', () {
      final events = nights([(4, 22, 0), (5, 22, 30), (6, 23, 0), (7, 21, 0)]);
      expect(gasPattern(events, now), isNull);
      expect(daysWithReturns(events, now), 4);
    });

    test('median, earliest and latest across 5 days', () {
      final events = nights([(3, 22, 0), (4, 22, 30), (5, 23, 0), (6, 21, 0), (7, 22, 15)]);
      final p = gasPattern(events, now)!;
      expect(p.days, 5);
      expect(p.medianMinute, 22 * 60 + 15);
      expect(p.earliestMinute, 21 * 60);
      expect(p.latestMinute, 23 * 60);
    });

    test('returns after midnight count with the evening before', () {
      // 23:30 and 00:30 should give a median near midnight, not near noon.
      final events = [
        ...nights([(2, 23, 30), (3, 23, 30), (4, 23, 30)]),
        gas(ReportState.nai, DateTime(2026, 12, 5, 20)),
        gas(ReportState.ache, DateTime(2026, 12, 6, 0, 30)),
        gas(ReportState.nai, DateTime(2026, 12, 6, 20)),
        gas(ReportState.ache, DateTime(2026, 12, 7, 0, 30)),
      ];
      final p = gasPattern(events, now)!;
      expect(p.medianMinute, 23 * 60 + 30);
      expect(p.latestMinute, 30);
    });

    test('an On report without a prior Off/Low is not a return', () {
      final events = [gas(ReportState.ache, DateTime(2026, 12, 7, 8)), gas(ReportState.ache, DateTime(2026, 12, 7, 20))];
      expect(gasReturns(events), isEmpty);
    });

    test('only the first return per day counts', () {
      final events = [
        gas(ReportState.nai, DateTime(2026, 12, 7, 9)),
        gas(ReportState.ache, DateTime(2026, 12, 7, 12)),
        gas(ReportState.low, DateTime(2026, 12, 7, 15)),
        gas(ReportState.ache, DateTime(2026, 12, 7, 22)),
      ];
      expect(gasReturns(events), [DateTime(2026, 12, 7, 12)]);
    });

    test('day segments cover 24 hours with gaps as unknown', () {
      final day = DateTime(2026, 12, 7);
      final events = [gas(ReportState.nai, DateTime(2026, 12, 7, 9)), gas(ReportState.ache, DateTime(2026, 12, 7, 12))];
      final segs = daySegments(events, day, now);
      expect(segs.first, const Segment(0, 540, DisplayState.unknown));
      expect(segs[1], const Segment(540, 720, DisplayState.nai));
      expect(segs[2], const Segment(720, 1080, DisplayState.ache)); // carries 6 h
      expect(segs.last.endMinute, 1440);
      expect(segs.fold<int>(0, (a, s) => a + s.endMinute - s.startMinute), 1440);
    });

    test('state carries over midnight into the next day', () {
      final events = [gas(ReportState.nai, DateTime(2026, 12, 6, 22))];
      final segs = daySegments(events, DateTime(2026, 12, 7), now);
      expect(segs.first, const Segment(0, 240, DisplayState.nai));
    });

    test('future time is never painted', () {
      final events = [gas(ReportState.ache, DateTime(2026, 12, 8, 11))];
      final segs = daySegments(events, DateTime(2026, 12, 8), now);
      expect(segs.firstWhere((s) => s.state == DisplayState.ache).endMinute, 12 * 60);
    });

    test('pruning drops old events and caps the count', () {
      final events = [
        gas(ReportState.nai, now.subtract(const Duration(days: 200))),
        for (var i = 0; i < 10; i++) gas(ReportState.ache, now.subtract(Duration(minutes: i))),
      ];
      final pruned = pruneDiary(events, now, maxEvents: 5);
      expect(pruned, hasLength(5));
      expect(pruned.every((e) => e.at.isAfter(now.subtract(const Duration(days: 120)))), isTrue);
    });

    test('diary json round-trips and rejects junk', () {
      final e = gas(ReportState.low, DateTime(2026, 12, 1, 20));
      final back = DiaryEvent.fromJson(e.toJson())!;
      expect((back.utility, back.state, back.at), (e.utility, e.state, e.at));
      expect(DiaryEvent.fromJson({'u': 'power', 's': 'low', 't': 1}), isNull);
      expect(DiaryEvent.fromJson('junk'), isNull);
    });
  });

  group('area timeline', () {
    test('always 24 slots ending with the current hour; ties go to the worse state', () {
      final now = DateTime(2026, 12, 1, 22, 40);
      final hour = DateTime(2026, 12, 1, 22);
      final buckets = [
        HourBucket(hourStart: hour, gas: const {ReportState.ache: 2, ReportState.nai: 2}, power: const {}),
        HourBucket(hourStart: hour.subtract(const Duration(hours: 1)), gas: const {ReportState.ache: 3, ReportState.low: 1}, power: const {}),
      ];
      final slots = last24Hours(buckets, Utility.gas, now);
      expect(slots, hasLength(24));
      expect(slots.last.start, hour);
      expect(slots.last.state, DisplayState.nai);
      expect(slots[22].state, DisplayState.ache);
      expect(slots.first.state, DisplayState.unknown);
    });
  });

  group('topics', () {
    test('match the server naming and stay valid', () {
      expect(topicName(Lang.bn, AlertKind.gasBack, 'mirpur-10'), 'bn_gas_back_mirpur-10');
      expect(topicName(Lang.en, AlertKind.notice, 'pallabi'), 'en_notice_pallabi');
      final topics = desiredTopics(lang: Lang.bn, followedAreaIds: ['mirpur-10', 'uttara'], enabled: {AlertKind.gasBack, AlertKind.notice});
      expect(topics, {'bn_gas_back_mirpur-10', 'bn_notice_mirpur-10', 'bn_gas_back_uttara', 'bn_notice_uttara'});
    });

    test('diff only sends changes', () {
      final d = diffTopics({'a', 'b'}, {'b', 'c'});
      expect(d.subscribe, {'c'});
      expect(d.unsubscribe, {'a'});
      expect(diffTopics({'a'}, {'a'}).isEmpty, isTrue);
    });
  });

  group('widget URIs', () {
    test('accepts only known actions and gas states', () {
      expect(parseWidgetUri(Uri.parse('gasache://report?state=ache'))?.state, ReportState.ache);
      expect(parseWidgetUri(Uri.parse('gasache://refresh'))?.action, 'refresh');
      expect(parseWidgetUri(Uri.parse('gasache://report?state=boom')), isNull);
      expect(parseWidgetUri(Uri.parse('https://evil.example/report?state=ache')), isNull);
      expect(parseWidgetUri(Uri.parse('gasache://delete')), isNull);
      expect(parseWidgetUri(null), isNull);
    });
  });

  group('area catalog', () {
    test('bundled list matches the server copy and has unique ids', () {
      final app = File('assets/areas.json').readAsStringSync();
      final shared = File('../shared/areas.json');
      if (shared.existsSync()) expect(app, shared.readAsStringSync(), reason: 'run: cp shared/areas.json app/assets/');
      final catalog = AreaCatalog.parse(app);
      final ids = catalog.all.map((a) => a.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(ids, everyElement(matches(RegExp(r'^[a-z0-9-]+$'))));
      expect(catalog.search('mirpur').length, greaterThanOrEqualTo(7));
      expect(catalog.search('মিরপুর').length, greaterThanOrEqualTo(7));
      expect(catalog.search('').length, ids.length);
    });
  });
}
