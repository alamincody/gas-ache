import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/strings.dart';
import 'core/theme.dart';
import 'data/models.dart';
import 'state/providers.dart';
import 'ui/area/area_detail_page.dart';
import 'ui/onboarding/language_page.dart';
import 'ui/shell/home_shell.dart';

final navigatorKey = GlobalKey<NavigatorState>();

class GasAcheApp extends ConsumerWidget {
  const GasAcheApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    // Keep push topics and the home-screen widget in sync with settings.
    ref.watch(topicSyncProvider);
    ref.watch(widgetSyncProvider);

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: S.forLang(lang).appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: Locale(lang.name),
      supportedLocales: const [Locale('bn'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const _Root(),
    );
  }
}

/// Chooses onboarding or the main app, and reacts to notification taps.
class _Root extends ConsumerStatefulWidget {
  const _Root();

  @override
  ConsumerState<_Root> createState() => _RootState();
}

class _RootState extends ConsumerState<_Root> with WidgetsBindingObserver {
  StreamSubscription<RemoteMessage>? _opened;
  StreamSubscription<RemoteMessage>? _foreground;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (ref.read(firebaseReadyProvider)) {
      _opened = FirebaseMessaging.onMessageOpenedApp.listen(_openFromMessage);
      _foreground = FirebaseMessaging.onMessage.listen(_showForeground);
      unawaited(FirebaseMessaging.instance.getInitialMessage().then((m) {
        if (m != null) _openFromMessage(m);
      }).catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_opened?.cancel());
    unawaited(_foreground?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // The widget may have sent reports while the app was in the background.
      unawaited(ref.read(settingsProvider.notifier).reload());
      unawaited(ref.read(diaryProvider.notifier).refresh());
    }
  }

  String? _areaFrom(RemoteMessage m) {
    final id = m.data['areaId'];
    return id is String && ref.read(catalogProvider).contains(id) ? id : null;
  }

  void _openFromMessage(RemoteMessage m) {
    final areaId = _areaFrom(m);
    if (areaId == null || !ref.read(settingsProvider).onboarded) return;
    unawaited(navigatorKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => AreaDetailPage(areaId: areaId))));
  }

  void _showForeground(RemoteMessage m) {
    final title = m.notification?.title;
    if (title == null) return;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    final areaId = _areaFrom(m);
    ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
      SnackBar(
        content: Text(title),
        duration: const Duration(seconds: 6),
        action: areaId == null
            ? null
            : SnackBarAction(label: S.of(ctx).lang == Lang.bn ? 'দেখুন' : 'View', onPressed: () => _openFromMessage(m)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final onboarded = ref.watch(settingsProvider.select((s) => s.onboarded));
    return onboarded ? const HomeShell() : const LanguagePage();
  }
}
