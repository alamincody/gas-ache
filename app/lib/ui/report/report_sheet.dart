import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../state/report_actions.dart';
import '../common/common_widgets.dart';
import '../common/status_widgets.dart';

Future<void> showReportSheet(BuildContext context, String areaId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ReportSheet(areaId: areaId),
  );
}

class ReportSheet extends ConsumerStatefulWidget {
  const ReportSheet({super.key, required this.areaId});
  final String areaId;

  @override
  ConsumerState<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<ReportSheet> {
  ({Utility utility, ReportState state})? _sending;

  Future<void> _send(Utility utility, ReportState state) async {
    if (_sending != null) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() => _sending = (utility: utility, state: state));
    final result = await sendReport(ref, areaId: widget.areaId, utility: utility, state: state);
    if (!mounted) return;
    setState(() => _sending = null);
    if (result.ok) {
      Navigator.of(context).pop();
    }
    showMessage(context, result.message);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final lang = ref.watch(langProvider);
    final area = ref.watch(catalogProvider).nameOf(widget.areaId, lang);
    final settings = ref.watch(settingsProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.reportQuestion(area), style: text.titleLarge),
          const SizedBox(height: 20),
          for (final utility in Utility.values) ...[
            Row(
              children: [
                Icon(utilityIcon(utility), size: 20),
                const SizedBox(width: 6),
                Text(utility == Utility.gas ? s.reportGasQuestion : s.reportPowerQuestion, style: text.titleMedium),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final state in utility.states) ...[
                  if (state != utility.states.first) const SizedBox(width: 10),
                  Expanded(
                    child: _StateButton(
                      utility: utility,
                      state: state,
                      busy: _sending?.utility == utility && _sending?.state == state,
                      enabled: _sending == null && settings.cooldownLeft(utility, now) == Duration.zero,
                      onPressed: () => _send(utility, state),
                    ),
                  ),
                ],
              ],
            ),
            if (settings.cooldownLeft(utility, now) > Duration.zero)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  s.cooldown((settings.cooldownLeft(utility, now).inSeconds / 60).ceil()),
                  style: text.bodySmall,
                ),
              ),
            const SizedBox(height: 22),
          ],
        ],
      ),
    );
  }
}

class _StateButton extends StatelessWidget {
  const _StateButton({
    required this.utility,
    required this.state,
    required this.busy,
    required this.enabled,
    required this.onPressed,
  });

  final Utility utility;
  final ReportState state;
  final bool busy;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.status;
    final display = state.display;
    final fg = p.fg(display);
    return Semantics(
      button: true,
      enabled: enabled,
      label: s.stateLong(utility, display),
      child: Material(
        color: enabled ? p.bg(display) : p.bg(display).withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          onTap: enabled ? onPressed : null,
          child: SizedBox(
            height: 84,
            child: ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
                  else
                    Icon(stateIcon(display), size: 28, color: enabled ? fg : fg.withValues(alpha: 0.5)),
                  const SizedBox(height: 6),
                  Text(
                    s.stateShort(utility, display),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: enabled ? fg : fg.withValues(alpha: 0.5),
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
