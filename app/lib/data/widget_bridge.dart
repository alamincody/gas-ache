import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import '../core/strings.dart';
import 'areas.dart';
import 'diary_store.dart';
import 'firebase_setup.dart';
import 'models.dart';
import 'parsers.dart';
import 'report_service.dart';
import 'settings_store.dart';

/// Android home-screen widget. iOS has no widget in v1.
abstract final class WidgetBridge {
  static const qualifiedProvider = 'com.gasache.app.GasWidgetProvider';

  static bool get supported => !kIsWeb && Platform.isAndroid;

  /// Pushes the latest home-area status to the widget.
  static Future<void> publish({
    required S s,
    required String? areaName,
    required UtilityStatus? gas,
    required DateTime now,
    String message = '',
  }) async {
    if (!supported) return;
    try {
      final display = gas?.displayAt(now, AppConfig.statusFreshFor) ?? DisplayState.unknown;
      final meta = switch (gas) {
        UtilityStatus g when display != DisplayState.unknown && g.lastReportAt != null =>
          '${g.confirmed ? s.confirmedBy(g.confirmations) : s.unconfirmed(g.reporters)} · ${s.clock(g.lastReportAt!)}',
        _ => s.noRecentReports,
      };
      await Future.wait([
        HomeWidget.saveWidgetData<String>('area_name', areaName ?? s.widgetPickArea),
        HomeWidget.saveWidgetData<bool>('has_area', areaName != null),
        HomeWidget.saveWidgetData<String>('gas_state', display.name),
        HomeWidget.saveWidgetData<String>('gas_title', s.gas),
        HomeWidget.saveWidgetData<String>('gas_label', s.stateLong(Utility.gas, display)),
        HomeWidget.saveWidgetData<String>('gas_meta', meta),
        HomeWidget.saveWidgetData<String>('btn_ache', s.stateShort(Utility.gas, DisplayState.ache)),
        HomeWidget.saveWidgetData<String>('btn_low', s.stateShort(Utility.gas, DisplayState.low)),
        HomeWidget.saveWidgetData<String>('btn_nai', s.stateShort(Utility.gas, DisplayState.nai)),
        HomeWidget.saveWidgetData<String>('message', message),
      ]);
      await HomeWidget.updateWidget(qualifiedAndroidName: qualifiedProvider);
    } catch (e) {
      debugPrint('Widget update failed: $e');
    }
  }
}

/// Only these URIs are accepted from the widget; anything else is ignored.
({String action, ReportState? state})? parseWidgetUri(Uri? uri) {
  if (uri == null || uri.scheme != 'gasache') return null;
  if (uri.host == 'refresh') return (action: 'refresh', state: null);
  if (uri.host == 'report') {
    final state = ReportState.parse(uri.queryParameters['state']);
    if (state == null || !Utility.gas.states.contains(state)) return null;
    return (action: 'report', state: state);
  }
  return null;
}

/// Runs in a background isolate when a widget button is tapped.
@pragma('vm:entry-point')
Future<void> widgetBackgroundCallback(Uri? uri) async {
  final parsed = parseWidgetUri(uri);
  if (parsed == null) return;
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final catalog = await AreaCatalog.load();
  final store = SettingsStore(prefs);
  final settings = store.load(isKnownArea: catalog.contains);
  final s = S.forLang(settings.lang);
  final now = DateTime.now();
  final home = settings.homeAreaId;
  final homeName = home == null ? null : catalog.nameOf(home, settings.lang);

  if (home == null || !await initFirebase()) {
    await WidgetBridge.publish(s: s, areaName: homeName, gas: null, now: now);
    return;
  }

  Future<UtilityStatus?> fetchGas() async {
    try {
      final snap = await FirebaseFirestore.instance.doc('areaStatus/$home').get();
      return parseAreaStatus(home, snap.data()).gas;
    } catch (_) {
      return null;
    }
  }

  if (parsed.action == 'refresh') {
    await WidgetBridge.publish(s: s, areaName: homeName, gas: await fetchGas(), now: now);
    return;
  }

  final state = parsed.state!;
  if (settings.cooldownLeft(Utility.gas, now) > Duration.zero) {
    await WidgetBridge.publish(s: s, areaName: homeName, gas: await fetchGas(), now: now, message: s.widgetWait);
    return;
  }

  final service = FunctionsReportService(
    FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion),
    FirebaseAuth.instance,
  );
  final outcome = await service.submit(areaId: home, utility: Utility.gas, state: state);
  switch (outcome) {
    case ReportSuccess(:final status):
      await DiaryStore(prefs).add(DiaryEvent(utility: Utility.gas, state: state, at: now));
      await store.save(settings.copyWith(lastReportAt: {...settings.lastReportAt, Utility.gas: now}));
      await WidgetBridge.publish(s: s, areaName: homeName, gas: status, now: now, message: s.widgetSent);
    case ReportCooldown():
      await WidgetBridge.publish(s: s, areaName: homeName, gas: await fetchGas(), now: now, message: s.widgetWait);
    case ReportFailure():
      await WidgetBridge.publish(s: s, areaName: homeName, gas: await fetchGas(), now: now, message: s.widgetFailed);
  }
}
