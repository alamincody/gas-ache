import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/models.dart';

IconData utilityIcon(Utility u) => u == Utility.gas ? Icons.local_fire_department_rounded : Icons.bolt_rounded;

IconData stateIcon(DisplayState s) => switch (s) {
      DisplayState.ache => Icons.check_circle_rounded,
      DisplayState.low => Icons.trending_down_rounded,
      DisplayState.nai => Icons.cancel_rounded,
      DisplayState.unknown => Icons.help_outline_rounded,
    };

/// Small rounded label: icon + word on a tinted background.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.utility, required this.state, this.dense = false});
  final Utility utility;
  final DisplayState state;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = context.status;
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 3 : 5),
      decoration: BoxDecoration(color: p.bg(state), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(stateIcon(state), size: dense ? 14 : 16, color: p.fg(state)),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              s.stateShort(utility, state),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (dense ? text.labelMedium : text.labelLarge)?.copyWith(color: p.fg(state), fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// A big status block for one utility in one area.
class UtilityStatusTile extends StatelessWidget {
  const UtilityStatusTile({super.key, required this.utility, required this.status, required this.now});
  final Utility utility;
  final UtilityStatus status;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.status;
    final text = Theme.of(context).textTheme;
    final display = status.displayAt(now, AppConfig.statusFreshFor);
    final at = status.lastReportAt;
    final detail = display == DisplayState.unknown
        ? s.noRecentReports
        : status.confirmed
            ? s.confirmedBy(status.confirmations)
            : s.unconfirmed(status.reporters);

    return Semantics(
      label: '${s.utility(utility)}: ${s.stateLong(utility, display)}. $detail',
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(
          color: p.bg(display),
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(utilityIcon(utility), size: 18, color: p.fg(display)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s.utility(utility),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge?.copyWith(color: p.fg(display)),
                    ),
                  ),
                  if (status.confirmed && display != DisplayState.unknown)
                    Icon(Icons.verified_rounded, size: 18, color: p.fg(display)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                s.stateLong(utility, display),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleLarge?.copyWith(color: p.fg(display), height: 1.15),
              ),
              const SizedBox(height: 6),
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: p.fg(display)),
              ),
              if (at != null && display != DisplayState.unknown) ...[
                const SizedBox(height: 2),
                Text(s.ago(at, now), style: text.bodySmall?.copyWith(color: p.fg(display).withValues(alpha: 0.85))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Coloured dots explaining status colours.
class StatusLegend extends StatelessWidget {
  const StatusLegend({super.key, required this.utility});
  final Utility utility;

  @override
  Widget build(BuildContext context) {
    final states = [...utility.states.map((e) => e.display), DisplayState.unknown];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final st in states) StatusPill(utility: utility, state: st, dense: true)],
    );
  }
}
