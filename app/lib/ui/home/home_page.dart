import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/firebase_setup.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../area/area_detail_page.dart';
import '../common/common_widgets.dart';
import '../common/status_widgets.dart';
import '../notices/notice_card.dart';
import '../onboarding/area_picker_page.dart';
import '../report/report_sheet.dart';
import '../settings/follow_actions.dart';
import '../settings/settings_page.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final settings = ref.watch(settingsProvider);
    final notices = ref.watch(noticesProvider(true)).value ?? const <Notice>[];
    final now = watchNow(ref);
    final latest = notices.where((n) => !n.endsAt.isBefore(now)).toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    return Scaffold(
      appBar: AppBar(
        title: const _Wordmark(),
        actions: [
          IconButton(
            tooltip: s.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage())),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          for (final id in settings.followed) {
            ref.invalidate(areaStatusProvider(id));
          }
          ref.invalidate(noticesProvider(true));
          await ref.read(settingsProvider.notifier).reload();
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            if (!firebaseConfigured)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: InfoBanner(
                  icon: Icons.construction_rounded,
                  text: 'Developer build: Firebase is not configured yet. Run "flutterfire configure" (see docs/DEPLOY.md).',
                ),
              ),
            SectionHeader(
              s.yourAreas,
              trailing: TextButton.icon(
                onPressed: () => _addArea(context, ref),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(s.addAreaShort, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            for (final id in settings.followed)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: AreaStatusCard(areaId: id, isHome: id == settings.homeAreaId),
              ),
            if (latest.isNotEmpty) ...[
              SectionHeader(s.latestNotice),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: NoticeCard(notice: latest.first),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _addArea(BuildContext context, WidgetRef ref) async {
    final picked = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const AreaPickerPage(mode: AreaPickerMode.follow)),
    );
    if (picked == null || !context.mounted) return;
    await followWithUnlock(context, ref, picked);
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: Brand.navy, borderRadius: BorderRadius.circular(9)),
          child: const Icon(Icons.local_fire_department_rounded, color: Brand.flame, size: 22),
        ),
        const SizedBox(width: 10),
        Text(s.appName),
      ],
    );
  }
}

/// One followed area: name, gas and power tiles, and a report button for home.
class AreaStatusCard extends ConsumerWidget {
  const AreaStatusCard({super.key, required this.areaId, required this.isHome});
  final String areaId;
  final bool isHome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final lang = ref.watch(langProvider);
    final name = ref.watch(catalogProvider).nameOf(areaId, lang);
    final async = ref.watch(areaStatusProvider(areaId));
    final status = async.value ?? AreaStatus.empty(areaId);
    final now = watchNow(ref);

    return Card(
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AreaDetailPage(areaId: areaId))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(name, style: text.titleLarge, overflow: TextOverflow.ellipsis)),
                  if (isHome)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: scheme.surfaceContainer, borderRadius: BorderRadius.circular(999)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.home_rounded, size: 14),
                          const SizedBox(width: 4),
                          Text(s.homeBadge, style: text.labelMedium),
                        ],
                      ),
                    ),
                  if (async.isLoading && async.value == null)
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: UtilityStatusTile(utility: Utility.gas, status: status.gas, now: now)),
                    const SizedBox(width: 10),
                    Expanded(child: UtilityStatusTile(utility: Utility.power, status: status.power, now: now)),
                  ],
                ),
              ),
              if (async.hasError && async.value == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(s.offlineBanner, style: text.bodySmall),
                ),
              if (isHome) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => showReportSheet(context, areaId),
                  icon: const Icon(Icons.campaign_rounded),
                  label: Text(s.reportNow),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
