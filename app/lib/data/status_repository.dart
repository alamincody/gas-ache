import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';
import 'parsers.dart';

/// Read-only access to public status data. Abstract so UI tests can fake it.
abstract class StatusRepository {
  Stream<AreaStatus> watchArea(String areaId);
  Stream<Map<String, AreaStatus>> watchAll();
  Stream<List<HourBucket>> watchHistory(String areaId, DateTime since);
  Stream<List<Notice>> watchNotices({List<String>? areaIds});
  Stream<Sponsor?> watchSponsor(String sponsorId);
}

class FirestoreStatusRepository implements StatusRepository {
  FirestoreStatusRepository(this._db);
  final FirebaseFirestore _db;

  // These limits must stay within the caps in firestore.rules.
  static const _statusLimit = 100;
  static const _historyLimit = 48;
  static const _noticeLimit = 50;

  @override
  Stream<AreaStatus> watchArea(String areaId) =>
      _db.doc('areaStatus/$areaId').snapshots().map((s) => parseAreaStatus(areaId, s.data()));

  @override
  Stream<Map<String, AreaStatus>> watchAll() => _db
      .collection('areaStatus')
      .limit(_statusLimit)
      .snapshots()
      .map((q) => {for (final d in q.docs) d.id: parseAreaStatus(d.id, d.data())});

  @override
  Stream<List<HourBucket>> watchHistory(String areaId, DateTime since) => _db
      .collection('areaHistory')
      .where('areaId', isEqualTo: areaId)
      .where('hourStart', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
      .orderBy('hourStart', descending: true)
      .limit(_historyLimit)
      .snapshots()
      .map((q) => [for (final d in q.docs) ?parseHourBucket(d.data())]);

  @override
  Stream<List<Notice>> watchNotices({List<String>? areaIds}) {
    Query<Map<String, Object?>> q = _db.collection('notices');
    if (areaIds != null) {
      if (areaIds.isEmpty) return Stream.value(const []);
      // array-contains-any accepts at most 30 values; we follow at most 5 areas.
      q = q.where('areaIds', arrayContainsAny: areaIds.take(30).toList());
    }
    return q
        .orderBy('createdAt', descending: true)
        .limit(_noticeLimit)
        .snapshots()
        .map((s) => [for (final d in s.docs) ?parseNotice(d.id, d.data())]);
  }

  @override
  Stream<Sponsor?> watchSponsor(String sponsorId) =>
      _db.doc('sponsors/$sponsorId').snapshots().map((s) => parseSponsor(s.id, s.data()));
}
