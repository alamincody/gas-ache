import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'diary_logic.dart';
import 'models.dart';

/// The person's own reports, kept only on this phone. Written both by the app
/// and by the home-screen widget's background isolate, so reads reload first.
class DiaryStore {
  DiaryStore(this._prefs);
  final SharedPreferences _prefs;

  static const _key = 'diary_v1';

  Future<List<DiaryEvent>> load() async {
    await _prefs.reload();
    return _decode(_prefs.getString(_key));
  }

  Future<List<DiaryEvent>> add(DiaryEvent event, {DateTime? now}) async {
    final events = await load();
    events.add(event);
    final pruned = pruneDiary(events, now ?? DateTime.now());
    await _prefs.setString(_key, jsonEncode([for (final e in pruned) e.toJson()]));
    return pruned;
  }

  static List<DiaryEvent> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [for (final item in decoded) ?DiaryEvent.fromJson(item)];
    } on FormatException {
      return [];
    }
  }
}
