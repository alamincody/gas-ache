import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/diary_logic.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../common/common_widgets.dart';
import '../report/report_sheet.dart';

class DiaryPage extends ConsumerWidget {
  const DiaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(settingsProvider);
    final async = ref.watch(diaryProvider);
    final now = watchNow(ref);
    final unlocked = settings.diaryUnlockedAt(now);
    final days = unlocked ? 30 : 7;

    return Scaffold(
      appBar: AppBar(title: Text(s.diaryTitle)),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => InlineError(onRetry: () => ref.invalidate(diaryProvider)),
        data: (events) {
          final pattern = gasPattern(events, now, lookbackDays: days);
          final have = daysWithReturns(events, now, lookbackDays: 7);
          return RefreshIndicator(
            onRefresh: () => ref.read(diaryProvider.notifier).refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                if (pattern != null)
                  _PatternCard(pattern: pattern)
                else
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.auto_graph_rounded, color: scheme.secondary, size: 28),
                          const SizedBox(height: 10),
                          Text(s.diaryEmptyTitle, style: text.titleMedium),
                          const SizedBox(height: 6),
                          Text(s.diaryEmptyBody, style: text.bodyMedium),
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(value: (have / minPatternDays).clamp(0.0, 1.0), minHeight: 8),
                          ),
                          const SizedBox(height: 6),
                          Text(s.diaryProgress(have.clamp(0, minPatternDays), minPatternDays), style: text.bodySmall),
                          if (settings.homeAreaId != null) ...[
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: () => showReportSheet(context, settings.homeAreaId!),
                              icon: const Icon(Icons.campaign_rounded),
                              label: Text(s.reportNow),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                SectionHeader(unlocked ? s.last30Days : s.last7Days, padding: const EdgeInsets.fromLTRB(4, 24, 4, 10)),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                    child: Column(
                      children: [
                        for (var i = 0; i < days; i++)
                          _DayRow(day: DateTime(now.year, now.month, now.day - i), events: events, now: now),
                        const SizedBox(height: 6),
                        const _HourAxis(),
                        const SizedBox(height: 10),
                        const _DiaryLegend(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (unlocked)
                  InfoBanner(icon: Icons.lock_open_rounded, text: s.unlockedUntil(s.dateTime(settings.diaryUnlockedUntil!)))
                else
                  OutlinedButton.icon(
                    onPressed: () async {
                      final earned = await ref.read(adsServiceProvider).showRewarded();
                      if (earned) {
                        await ref.read(settingsProvider.notifier).unlockDiary(DateTime.now());
                      } else if (context.mounted) {
                        showMessage(context, s.adNotReady);
                      }
                    },
                    icon: const Icon(Icons.play_circle_outline_rounded),
                    label: Text(s.unlock30),
                  ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline_rounded, size: 14, color: text.bodySmall?.color),
                    const SizedBox(width: 6),
                    Flexible(child: Text(s.diaryPrivacy, style: text.bodySmall, textAlign: TextAlign.center)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PatternCard extends StatelessWidget {
  const _PatternCard({required this.pattern});
  final GasPattern pattern;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Brand.navy, borderRadius: BorderRadius.circular(AppTheme.radius)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.local_fire_department_rounded, color: Brand.flame, size: 30),
          const SizedBox(height: 12),
          Text(
            s.usuallyBack(s.clockMinutes(pattern.medianMinute)),
            style: text.headlineSmall?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            s.diaryRange(s.clockMinutes(pattern.earliestMinute), s.clockMinutes(pattern.latestMinute), pattern.days),
            style: text.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.events, required this.now});
  final DateTime day;
  final List<DiaryEvent> events;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.status;
    final segments = daySegments(events, day, now);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              '${s.weekday(day)} ${s.n(day.day)}',
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 18,
                child: Row(
                  children: [
                    for (final seg in segments)
                      Expanded(
                        flex: seg.endMinute - seg.startMinute,
                        child: ColoredBox(color: seg.state == DisplayState.unknown ? p.unknownBg : p.fg(seg.state)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HourAxis extends StatelessWidget {
  const _HourAxis();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final style = Theme.of(context).textTheme.bodySmall;
    return Row(
      children: [
        const SizedBox(width: 64),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final h in const [0, 6, 12, 18, 24]) Text(s.n(h), style: style)],
          ),
        ),
      ],
    );
  }
}

class _DiaryLegend extends StatelessWidget {
  const _DiaryLegend();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.status;
    final style = Theme.of(context).textTheme.bodySmall;
    Widget dot(Color c, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 5),
            Text(label, style: style),
          ],
        );
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        dot(p.acheFg, s.stateShort(Utility.gas, DisplayState.ache)),
        dot(p.lowFg, s.stateShort(Utility.gas, DisplayState.low)),
        dot(p.naiFg, s.stateShort(Utility.gas, DisplayState.nai)),
        dot(p.unknownBg, s.diaryLegendNoData),
      ],
    );
  }
}
