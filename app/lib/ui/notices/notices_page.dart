import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../common/common_widgets.dart';
import 'notice_card.dart';

class NoticesPage extends ConsumerStatefulWidget {
  const NoticesPage({super.key});

  @override
  ConsumerState<NoticesPage> createState() => _NoticesPageState();
}

class _NoticesPageState extends ConsumerState<NoticesPage> {
  bool _mine = true;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final async = ref.watch(noticesProvider(_mine));
    final now = watchNow(ref);

    List<Notice> sorted(List<Notice> list) {
      // Running and upcoming first (soonest first), then ended (newest first).
      final open = list.where((n) => !n.endsAt.isBefore(now)).toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt));
      final ended = list.where((n) => n.endsAt.isBefore(now)).toList()..sort((a, b) => b.endsAt.compareTo(a.endsAt));
      return [...open, ...ended.take(20)];
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.noticesTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text(s.myAreas), icon: const Icon(Icons.home_outlined)),
                  ButtonSegment(value: false, label: Text(s.allAreas), icon: const Icon(Icons.public_rounded)),
                ],
                selected: {_mine},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _mine = v.first),
              ),
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => InlineError(onRetry: () => ref.invalidate(noticesProvider(_mine))),
              data: (list) {
                final items = sorted(list);
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  children: [
                    InfoBanner(icon: Icons.info_outline_rounded, text: s.notAffiliated),
                    const SizedBox(height: 12),
                    if (items.isEmpty)
                      EmptyState(icon: Icons.campaign_outlined, title: s.noNoticesTitle, body: s.noNoticesBody)
                    else
                      for (final n in items) ...[NoticeCard(notice: n), const SizedBox(height: noticeGap)],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
