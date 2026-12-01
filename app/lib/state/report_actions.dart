import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';
import '../core/strings.dart';
import '../data/models.dart';
import '../data/report_service.dart';
import 'providers.dart';

class ReportResult {
  const ReportResult({required this.ok, required this.message});
  final bool ok;
  final String message;
}

/// Sends a report and updates local state (diary, cooldown). Returns the
/// message to show the person.
Future<ReportResult> sendReport(
  WidgetRef ref, {
  required String areaId,
  required Utility utility,
  required ReportState state,
}) async {
  final S s = ref.read(stringsProvider);
  final now = ref.read(timeSourceProvider)();
  final settings = ref.read(settingsProvider);
  final wait = settings.cooldownLeft(utility, now);
  if (wait > Duration.zero) {
    return ReportResult(ok: false, message: s.cooldown((wait.inSeconds / 60).ceil()));
  }

  final outcome = await ref.read(reportServiceProvider).submit(areaId: areaId, utility: utility, state: state);
  switch (outcome) {
    case ReportSuccess():
      await ref.read(settingsProvider.notifier).markReported(utility, now);
      // The diary records reports for the home area only: it describes your own supply.
      if (areaId == settings.homeAreaId) {
        await ref.read(diaryProvider.notifier).add(DiaryEvent(utility: utility, state: state, at: now));
      }
      return ReportResult(ok: true, message: s.reportSent);
    case ReportCooldown(:final wait):
      // Align the local countdown with the server's.
      await ref.read(settingsProvider.notifier).markReported(utility, now.subtract(AppConfig.reportCooldown).add(wait));
      return ReportResult(ok: false, message: s.cooldown((wait.inSeconds / 60).ceil().clamp(1, 60)));
    case ReportFailure(:final kind):
      return ReportResult(
        ok: false,
        message: switch (kind) {
          ReportFailureKind.offline => s.errOffline,
          ReportFailureKind.verify => s.errVerify,
          ReportFailureKind.notSignedIn => s.errNotSignedIn,
          ReportFailureKind.generic => s.errGeneric,
        },
      );
  }
}
