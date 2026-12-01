import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../common/common_widgets.dart';
import '../common/status_widgets.dart';

class NoticeCard extends ConsumerWidget {
  const NoticeCard({super.key, required this.notice});
  final Notice notice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final p = context.status;
    final lang = ref.watch(langProvider);
    final catalog = ref.watch(catalogProvider);
    final now = watchNow(ref);

    final (label, fg, bg) = notice.isActiveAt(now)
        ? (s.activeNow, p.naiFg, p.naiBg)
        : notice.isUpcomingAt(now)
            ? (s.upcoming, p.lowFg, p.lowBg)
            : (s.ended, p.unknownFg, p.unknownBg);

    final sameDay = notice.startsAt.year == notice.endsAt.year &&
        notice.startsAt.month == notice.endsAt.month &&
        notice.startsAt.day == notice.endsAt.day;
    final when = sameDay
        ? '${s.weekday(notice.startsAt)} ${s.dayMonth(notice.startsAt)}, ${s.clock(notice.startsAt)} – ${s.clock(notice.endsAt)}'
        : '${s.dateTime(notice.startsAt)} – ${s.dateTime(notice.endsAt)}';
    final areas = notice.areaIds.map((id) => catalog.nameOf(id, lang)).join(', ');

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(utilityIcon(notice.utility), size: 18, color: scheme.onSurface.withValues(alpha: 0.75)),
                const SizedBox(width: 6),
                Expanded(child: Text(s.source(notice.source), style: text.labelLarge)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
                  child: Text(label, style: text.labelMedium?.copyWith(color: fg, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(notice.summary(lang), style: text.bodyLarge),
            const SizedBox(height: 10),
            _MetaRow(icon: Icons.schedule_rounded, text: when),
            const SizedBox(height: 4),
            _MetaRow(icon: Icons.place_outlined, text: areas),
            if (notice.sourceUrl.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 0)),
                  onPressed: () => openLink(context, notice.sourceUrl),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(s.viewSource),
                ),
              )
            else
              const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 15, color: style?.color)),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

/// Radius used by notices list separators, kept with the theme.
const double noticeGap = AppTheme.radiusSmall;
