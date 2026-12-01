import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../area/area_detail_page.dart';
import '../common/common_widgets.dart';
import '../common/status_widgets.dart';

/// Every area at a glance, grouped by zone.
class BoardPage extends ConsumerStatefulWidget {
  const BoardPage({super.key});

  @override
  ConsumerState<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends ConsumerState<BoardPage> {
  Utility _utility = Utility.gas;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final lang = ref.watch(langProvider);
    final catalog = ref.watch(catalogProvider);
    final async = ref.watch(allStatusesProvider);
    final statuses = async.value ?? const <String, AreaStatus>{};
    final now = watchNow(ref);
    final matches = catalog.search(_query).map((a) => a.id).toSet();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.boardTitle),
            Text(s.boardSubtitle, style: text.bodySmall),
          ],
        ),
        toolbarHeight: 64,
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(allStatusesProvider),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<Utility>(
                      segments: [
                        for (final u in Utility.values)
                          ButtonSegment(value: u, label: Text(s.utility(u)), icon: Icon(utilityIcon(u))),
                      ],
                      selected: {_utility},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => setState(() => _utility = v.first),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      onChanged: (v) => setState(() => _query = v),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: s.searchAreas,
                        prefixIcon: const Icon(Icons.search_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    StatusLegend(utility: _utility),
                    if (async.hasError && async.value == null)
                      InlineError(onRetry: () => ref.invalidate(allStatusesProvider)),
                  ],
                ),
              ),
            ),
            for (final zone in catalog.zones)
              if (zone.areas.any((a) => matches.contains(a.id))) ...[
                SliverToBoxAdapter(child: SectionHeader(zone.name(lang), padding: const EdgeInsets.fromLTRB(20, 20, 20, 8))),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      mainAxisExtent: 104,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    delegate: SliverChildListDelegate([
                      for (final area in zone.areas)
                        if (matches.contains(area.id))
                          _AreaTile(
                            area: area,
                            lang: lang,
                            utility: _utility,
                            status: (statuses[area.id] ?? AreaStatus.empty(area.id)).of(_utility),
                            now: now,
                          ),
                    ]),
                  ),
                ),
              ],
            if (matches.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(icon: Icons.search_off_rounded, title: s.noAreaMatches, body: ''),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }
}

class _AreaTile extends StatelessWidget {
  const _AreaTile({required this.area, required this.lang, required this.utility, required this.status, required this.now});
  final Area area;
  final Lang lang;
  final Utility utility;
  final UtilityStatus status;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final display = status.displayAt(now, AppConfig.statusFreshFor);
    final at = status.lastReportAt;
    return Card(
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AreaDetailPage(areaId: area.id))),
        child: Semantics(
          label: '${area.name(lang)}: ${s.stateLong(utility, display)}',
          button: true,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(area.name(lang), style: text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Row(
                    children: [
                      Flexible(child: StatusPill(utility: utility, state: display, dense: true)),
                      const SizedBox(width: 4),
                      if (status.confirmed && display != DisplayState.unknown)
                        Icon(Icons.verified_rounded, size: 16, color: context.status.fg(display)),
                    ],
                  ),
                  Text(
                    display == DisplayState.unknown || at == null ? '—' : s.ago(at, now),
                    style: text.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
