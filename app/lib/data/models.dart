import 'package:flutter/foundation.dart';

enum Utility {
  gas,
  power;

  List<ReportState> get states => switch (this) {
        Utility.gas => const [ReportState.ache, ReportState.low, ReportState.nai],
        Utility.power => const [ReportState.ache, ReportState.nai],
      };

  static Utility? parse(Object? v) => switch (v) {
        'gas' => Utility.gas,
        'power' => Utility.power,
        _ => null,
      };
}

/// What a person reports. "ache" = available, "low" = weak, "nai" = none.
enum ReportState {
  ache,
  low,
  nai;

  static ReportState? parse(Object? v) => switch (v) {
        'ache' => ReportState.ache,
        'low' => ReportState.low,
        'nai' => ReportState.nai,
        _ => null,
      };

  DisplayState get display => switch (this) {
        ReportState.ache => DisplayState.ache,
        ReportState.low => DisplayState.low,
        ReportState.nai => DisplayState.nai,
      };
}

/// What the app shows: a reported state, or unknown when data is missing/stale.
enum DisplayState { ache, low, nai, unknown }

enum Lang {
  bn,
  en;

  static Lang parse(Object? v) => v == 'en' ? Lang.en : Lang.bn;
}

@immutable
class Area {
  const Area({required this.id, required this.nameEn, required this.nameBn, required this.zoneId});
  final String id;
  final String nameEn;
  final String nameBn;
  final String zoneId;

  String name(Lang lang) => lang == Lang.bn ? nameBn : nameEn;

  @override
  bool operator ==(Object other) => other is Area && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

@immutable
class Zone {
  const Zone({required this.id, required this.nameEn, required this.nameBn, required this.areas});
  final String id;
  final String nameEn;
  final String nameBn;
  final List<Area> areas;

  String name(Lang lang) => lang == Lang.bn ? nameBn : nameEn;
}

@immutable
class UtilityStatus {
  const UtilityStatus({
    required this.state,
    required this.confirmations,
    required this.reporters,
    required this.confirmed,
    required this.lastReportAt,
  });

  static const empty = UtilityStatus(state: null, confirmations: 0, reporters: 0, confirmed: false, lastReportAt: null);

  final ReportState? state;
  final int confirmations;
  final int reporters;
  final bool confirmed;
  final DateTime? lastReportAt;

  /// Shown state, treating data older than [freshFor] as unknown.
  DisplayState displayAt(DateTime now, Duration freshFor) {
    final s = state;
    final at = lastReportAt;
    if (s == null || at == null) return DisplayState.unknown;
    if (now.difference(at) > freshFor) return DisplayState.unknown;
    return s.display;
  }

  bool isFreshAt(DateTime now, Duration freshFor) => displayAt(now, freshFor) != DisplayState.unknown;
}

@immutable
class AreaStatus {
  const AreaStatus({required this.areaId, required this.gas, required this.power});
  final String areaId;
  final UtilityStatus gas;
  final UtilityStatus power;

  UtilityStatus of(Utility u) => u == Utility.gas ? gas : power;

  static AreaStatus empty(String areaId) => AreaStatus(areaId: areaId, gas: UtilityStatus.empty, power: UtilityStatus.empty);
}

/// Who issued an official notice. (Named to avoid clashing with Riverpod.)
enum NoticeSource {
  titas,
  desco,
  dpdc,
  other;

  static NoticeSource parse(Object? v) => switch (v) {
        'titas' => NoticeSource.titas,
        'desco' => NoticeSource.desco,
        'dpdc' => NoticeSource.dpdc,
        _ => NoticeSource.other,
      };
}

@immutable
class Notice {
  const Notice({
    required this.id,
    required this.source,
    required this.utility,
    required this.areaIds,
    required this.startsAt,
    required this.endsAt,
    required this.summaryBn,
    required this.summaryEn,
    required this.sourceUrl,
    required this.createdAt,
  });

  final String id;
  final NoticeSource source;
  final Utility utility;
  final List<String> areaIds;
  final DateTime startsAt;
  final DateTime endsAt;
  final String summaryBn;
  final String summaryEn;
  final String sourceUrl;
  final DateTime createdAt;

  String summary(Lang lang) => lang == Lang.en && summaryEn.isNotEmpty ? summaryEn : summaryBn;

  bool isActiveAt(DateTime now) => !now.isBefore(startsAt) && now.isBefore(endsAt);
  bool isUpcomingAt(DateTime now) => now.isBefore(startsAt);
}

@immutable
class Sponsor {
  const Sponsor({
    required this.id,
    required this.titleBn,
    required this.titleEn,
    required this.bodyBn,
    required this.bodyEn,
    required this.url,
    required this.ctaBn,
    required this.ctaEn,
  });

  final String id;
  final String titleBn, titleEn, bodyBn, bodyEn, url, ctaBn, ctaEn;

  String title(Lang l) => l == Lang.bn ? titleBn : titleEn;
  String body(Lang l) => l == Lang.bn ? bodyBn : bodyEn;
  String cta(Lang l) => l == Lang.bn ? ctaBn : ctaEn;
}

/// Report counts for one UTC hour.
@immutable
class HourBucket {
  const HourBucket({required this.hourStart, required this.gas, required this.power});
  final DateTime hourStart;
  final Map<ReportState, int> gas;
  final Map<ReportState, int> power;

  Map<ReportState, int> of(Utility u) => u == Utility.gas ? gas : power;
}

/// One of the person's own reports, stored only on the phone.
@immutable
class DiaryEvent {
  const DiaryEvent({required this.utility, required this.state, required this.at});
  final Utility utility;
  final ReportState state;
  final DateTime at;

  Map<String, Object> toJson() => {'u': utility.name, 's': state.name, 't': at.millisecondsSinceEpoch};

  static DiaryEvent? fromJson(Object? json) {
    if (json is! Map) return null;
    final u = Utility.parse(json['u']);
    final s = ReportState.parse(json['s']);
    final t = json['t'];
    if (u == null || s == null || t is! int) return null;
    if (!u.states.contains(s)) return null;
    return DiaryEvent(utility: u, state: s, at: DateTime.fromMillisecondsSinceEpoch(t));
  }
}

/// Alert kinds; names match the server's topic events.
enum AlertKind {
  gasBack('gas_back'),
  gasGone('gas_gone'),
  powerCut('power_cut'),
  powerBack('power_back'),
  notice('notice');

  const AlertKind(this.topicEvent);
  final String topicEvent;
}
