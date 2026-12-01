import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';

/// The fixed list of supported neighbourhoods, bundled with the app.
/// The same file is deployed with the Cloud Functions, which reject unknown ids.
class AreaCatalog {
  AreaCatalog(this.zones) : _byId = {for (final z in zones) for (final a in z.areas) a.id: a};

  final List<Zone> zones;
  final Map<String, Area> _byId;

  List<Area> get all => [for (final z in zones) ...z.areas];
  Area? byId(String? id) => id == null ? null : _byId[id];
  bool contains(String? id) => id != null && _byId.containsKey(id);

  String nameOf(String id, Lang lang) => _byId[id]?.name(lang) ?? id;

  /// Case- and script-insensitive search over both names.
  List<Area> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all.where((a) => a.nameEn.toLowerCase().contains(q) || a.nameBn.contains(q) || a.id.contains(q)).toList();
  }

  static AreaCatalog parse(String jsonText) {
    final root = jsonDecode(jsonText);
    if (root is! Map || root['zones'] is! List) throw const FormatException('areas.json: missing zones');
    final zones = <Zone>[];
    for (final z in root['zones'] as List) {
      if (z is! Map) continue;
      final zoneId = z['id'];
      if (zoneId is! String) continue;
      final areas = <Area>[];
      for (final a in (z['areas'] as List? ?? const [])) {
        if (a is! Map) continue;
        final id = a['id'], en = a['nameEn'], bn = a['nameBn'];
        if (id is String && en is String && bn is String) {
          areas.add(Area(id: id, nameEn: en, nameBn: bn, zoneId: zoneId));
        }
      }
      zones.add(Zone(id: zoneId, nameEn: '${z['nameEn']}', nameBn: '${z['nameBn']}', areas: areas));
    }
    return AreaCatalog(zones);
  }

  static Future<AreaCatalog> load() async => parse(await rootBundle.loadString('assets/areas.json'));
}
