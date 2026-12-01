import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';

/// Defensive conversion of Firestore data into models. Malformed fields fall
/// back to safe defaults instead of throwing.

DateTime? _time(Object? v) => switch (v) {
      Timestamp t => t.toDate(),
      int ms => DateTime.fromMillisecondsSinceEpoch(ms),
      _ => null,
    };

int _int(Object? v) => v is int ? (v < 0 ? 0 : v) : (v is num ? v.toInt().clamp(0, 1 << 30) : 0);

String _str(Object? v, {int max = 1000}) {
  if (v is! String) return '';
  return v.length > max ? v.substring(0, max) : v;
}

UtilityStatus parseUtilityStatus(Utility u, Object? raw) {
  if (raw is! Map) return UtilityStatus.empty;
  final state = ReportState.parse(raw['state']);
  return UtilityStatus(
    state: state != null && u.states.contains(state) ? state : null,
    confirmations: _int(raw['confirmations']),
    reporters: _int(raw['reporters']),
    confirmed: raw['confirmed'] == true,
    lastReportAt: _time(raw['lastReportAt']),
  );
}

AreaStatus parseAreaStatus(String areaId, Map<String, Object?>? data) {
  if (data == null) return AreaStatus.empty(areaId);
  return AreaStatus(
    areaId: areaId,
    gas: parseUtilityStatus(Utility.gas, data['gas']),
    power: parseUtilityStatus(Utility.power, data['power']),
  );
}

Map<ReportState, int> _counts(Utility u, Object? raw) {
  if (raw is! Map) return const {};
  return {
    for (final s in u.states)
      if (_int(raw[s.name]) > 0) s: _int(raw[s.name]),
  };
}

HourBucket? parseHourBucket(Map<String, Object?> data) {
  final start = _time(data['hourStart']);
  if (start == null) return null;
  return HourBucket(hourStart: start, gas: _counts(Utility.gas, data['gas']), power: _counts(Utility.power, data['power']));
}

/// Only https links are ever opened from notices or sponsor cards.
bool isSafeHttpsUrl(String url) {
  final uri = Uri.tryParse(url);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty;
}

/// A plain phone link such as tel:+8801700000000.
bool isSafePhoneUrl(String url) => RegExp(r'^tel:\+?[0-9]{6,15}$').hasMatch(url);

Notice? parseNotice(String id, Map<String, Object?> data) {
  final utility = Utility.parse(data['utility']);
  final startsAt = _time(data['startsAt']);
  final endsAt = _time(data['endsAt']);
  final summaryBn = _str(data['summaryBn'], max: 400);
  if (utility == null || startsAt == null || endsAt == null || summaryBn.isEmpty) return null;
  final rawAreas = data['areaIds'];
  final url = _str(data['sourceUrl'], max: 500);
  return Notice(
    id: id,
    source: NoticeSource.parse(data['provider']),
    utility: utility,
    areaIds: rawAreas is List ? [for (final a in rawAreas) if (a is String) a] : const [],
    startsAt: startsAt,
    endsAt: endsAt,
    summaryBn: summaryBn,
    summaryEn: _str(data['summaryEn'], max: 400),
    sourceUrl: isSafeHttpsUrl(url) ? url : '',
    createdAt: _time(data['createdAt']) ?? startsAt,
  );
}

Sponsor? parseSponsor(String id, Map<String, Object?>? data) {
  if (data == null || data['active'] != true) return null;
  final url = _str(data['url'], max: 500);
  final titleBn = _str(data['titleBn'], max: 80);
  final titleEn = _str(data['titleEn'], max: 80);
  if (!isSafeHttpsUrl(url) && !isSafePhoneUrl(url)) return null;
  if (titleBn.isEmpty && titleEn.isEmpty) return null;
  return Sponsor(
    id: id,
    titleBn: titleBn.isEmpty ? titleEn : titleBn,
    titleEn: titleEn.isEmpty ? titleBn : titleEn,
    bodyBn: _str(data['bodyBn'], max: 200),
    bodyEn: _str(data['bodyEn'], max: 200),
    url: url,
    ctaBn: _str(data['ctaBn'], max: 30).isEmpty ? 'বিস্তারিত' : _str(data['ctaBn'], max: 30),
    ctaEn: _str(data['ctaEn'], max: 30).isEmpty ? 'Learn more' : _str(data['ctaEn'], max: 30),
  );
}
