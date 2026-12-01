import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/history_logic.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../common/common_widgets.dart';
import '../common/status_widgets.dart';
import '../notices/notice_card.dart';
import '../report/report_sheet.dart';
import '../settings/follow_actions.dart';
import 'sponsor_card.dart';

class AreaDetailPage extends ConsumerStatefulWidget {
  const AreaDetailPage({super.key, required this.areaId});
  final String areaId;

  @override
  ConsumerState<AreaDetailPage> createState() => _AreaDetailPageState();
}

class _AreaDetailPageState extends ConsumerState<AreaDetailPage> {
  Utility _timelineUtility = Utility.gas;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = ref.watch(langProvider);
    final settings = ref.watch(settingsProvider);
    final name = ref.watch(catalogProvider).nameOf(widget.areaId, lang);
    final status = ref.watch(areaStatusProvider(widget.areaId)).value ?? AreaStatus.empty(widget.areaId);
    final now = watchNow(ref);
    final following = settings.isFollowing(widget.areaId);
    final isHome = settings.homeAreaId == widget.areaId;
    final gasDisplay = status.gas.displayAt(now, AppConfig.statusFreshFor);
    final notices = ref.watch(noticesForAreaProvider(widget.areaId)).where((n) => !n.endsAt.isBefore(now)).toList();
    final slots = ref.watch(timelineProvider((areaId: widget.areaId, utility: _timelineUtility)));

    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [
          if (!isHome)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'home') {
                  await ref.read(settingsProvider.notifier).setHome(widget.areaId);
                  if (context.mounted) showMessage(context, s.homeAreaSet);
                }
              },
              itemBuilder: (_) => [PopupMenuItem(value: 'home', child: Text(s.setAsHome))],
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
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
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => showReportSheet(context, widget.areaId),
            icon: const Icon(Icons.campaign_rounded),
            label: Text(s.reportForThisArea, textAlign: TextAlign.center),
          ),
          if (!isHome) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => following
                  ? ref.read(settingsProvider.notifier).unfollow(widget.areaId)
                  : followWithUnlock(context, ref, widget.areaId),
              icon: Icon(following ? Icons.notifications_active_rounded : Icons.notifications_none_rounded),
              label: Text(following ? s.following : s.follow),
            ),
          ],
          if (gasDisplay == DisplayState.low || gasDisplay == DisplayState.nai) ...[
            const SizedBox(height: 16),
            const SponsorSlot(),
          ],
          SectionHeader(
            s.last24h,
            padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
            trailing: SegmentedButton<Utility>(
              segments: [for (final u in Utility.values) ButtonSegment(value: u, icon: Icon(utilityIcon(u)), tooltip: s.utility(u))],
              selected: {_timelineUtility},
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              onSelectionChanged: (v) => setState(() => _timelineUtility = v.first),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: slots == null
                  ? const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()))
                  : TimelineStrip(slots: slots, utility: _timelineUtility),
            ),
          ),
          if (notices.isNotEmpty) ...[
            SectionHeader(s.noticesForArea, padding: const EdgeInsets.fromLTRB(4, 24, 4, 10)),
            for (final n in notices) ...[NoticeCard(notice: n), const SizedBox(height: 10)],
          ],
        ],
      ),
    );
  }
}

class TimelineStrip extends StatelessWidget {
  const TimelineStrip({super.key, required this.slots, required this.utility});
  final List<HourSlot> slots;
  final Utility utility;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.status;
    final text = Theme.of(context).textTheme;
    final hasData = slots.any((x) => x.reports > 0);
    final summary = slots
        .where((x) => x.reports > 0)
        .map((x) => '${s.clock(x.start)} ${s.stateShort(utility, x.state)}')
        .join(', ');

    return Semantics(
      label: '${s.last24h}: ${hasData ? summary : s.noHistory}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 40,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < slots.length; i++) ...[
                    if (i > 0) const SizedBox(width: 2),
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: slots[i].state == DisplayState.unknown ? p.unknownBg : p.fg(slots[i].state),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: Text(s.hoursAgoAxis, style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Expanded(
                  child: Text(
                    s.clock(slots[slots.length ~/ 2].start),
                    style: text.bodySmall,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(child: Text(s.now, style: text.bodySmall, textAlign: TextAlign.end, maxLines: 1)),
              ],
            ),
            if (!hasData) ...[
              const SizedBox(height: 10),
              Text(s.noHistory, style: text.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
