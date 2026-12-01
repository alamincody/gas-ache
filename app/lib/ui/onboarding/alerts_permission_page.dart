import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';

/// Explains the one alert that matters before Android/iOS shows its prompt.
class AlertsPermissionPage extends ConsumerStatefulWidget {
  const AlertsPermissionPage({super.key});

  @override
  ConsumerState<AlertsPermissionPage> createState() => _AlertsPermissionPageState();
}

class _AlertsPermissionPageState extends ConsumerState<AlertsPermissionPage> {
  bool _busy = false;

  Future<void> _finish({required bool ask}) async {
    if (_busy) return;
    setState(() => _busy = true);
    if (ask) {
      try {
        await ref.read(alertsServiceProvider)?.requestPermission();
      } catch (_) {
        // The person can turn alerts on later in Settings.
      }
    }
    await ref.read(settingsProvider.notifier).completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final p = context.status;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(color: p.acheBg, shape: BoxShape.circle),
                  child: Icon(Icons.notifications_active_rounded, size: 56, color: p.acheFg),
                ),
              ),
              const SizedBox(height: 32),
              Text(s.alertsTitle, textAlign: TextAlign.center, style: text.headlineSmall),
              const SizedBox(height: 12),
              Text(s.alertsBody, textAlign: TextAlign.center, style: text.bodyLarge),
              const Spacer(flex: 2),
              FilledButton(
                onPressed: _busy ? null : () => _finish(ask: true),
                style: FilledButton.styleFrom(backgroundColor: Brand.navy, foregroundColor: Colors.white),
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(s.alertsAllow),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: _busy ? null : () => _finish(ask: false), child: Text(s.notNow)),
            ],
          ),
        ),
      ),
    );
  }
}
