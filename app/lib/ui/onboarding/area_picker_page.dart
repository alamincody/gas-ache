import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../common/common_widgets.dart';
import 'alerts_permission_page.dart';

enum AreaPickerMode { onboarding, changeHome, follow }

/// Searchable list of areas grouped by zone.
class AreaPickerPage extends ConsumerStatefulWidget {
  const AreaPickerPage({super.key, required this.mode});
  final AreaPickerMode mode;

  @override
  ConsumerState<AreaPickerPage> createState() => _AreaPickerPageState();
}

class _AreaPickerPageState extends ConsumerState<AreaPickerPage> {
  String _query = '';

  Future<void> _pick(String areaId) async {
    switch (widget.mode) {
      case AreaPickerMode.onboarding:
        await ref.read(settingsProvider.notifier).setHome(areaId);
        if (!mounted) return;
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AlertsPermissionPage()));
      case AreaPickerMode.changeHome:
        await ref.read(settingsProvider.notifier).setHome(areaId);
        if (mounted) Navigator.of(context).pop(areaId);
      case AreaPickerMode.follow:
        Navigator.of(context).pop(areaId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final lang = ref.watch(langProvider);
    final catalog = ref.watch(catalogProvider);
    final settings = ref.watch(settingsProvider);
    final matches = catalog.search(_query).map((a) => a.id).toSet();
    final onboarding = widget.mode == AreaPickerMode.onboarding;

    return Scaffold(
      appBar: AppBar(title: Text(onboarding ? '' : (widget.mode == AreaPickerMode.follow ? s.addArea : s.homeArea))),
      body: CustomScrollView(
        slivers: [
          if (onboarding)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.pickHomeTitle, style: text.headlineSmall),
                    const SizedBox(height: 8),
                    Text(s.pickHomeBody, style: text.bodyMedium),
                  ],
                ),
              ),
            ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SearchHeader(
              hint: s.searchAreas,
              background: Theme.of(context).scaffoldBackgroundColor,
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (matches.isEmpty)
            SliverToBoxAdapter(child: EmptyState(icon: Icons.search_off_rounded, title: s.noAreaMatches, body: '')),
          for (final zone in catalog.zones)
            if (zone.areas.any((a) => matches.contains(a.id))) ...[
              SliverToBoxAdapter(child: SectionHeader(zone.name(lang), padding: const EdgeInsets.fromLTRB(20, 16, 20, 4))),
              SliverList.list(
                children: [
                  for (final area in zone.areas)
                    if (matches.contains(area.id)) _tile(area, lang, settings.homeAreaId, settings.followed),
                ],
              ),
            ],
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  Widget _tile(Area area, Lang lang, String? home, List<String> followed) {
    final isHome = area.id == home;
    final isFollowed = followed.contains(area.id);
    final disabled = widget.mode == AreaPickerMode.follow && isFollowed;
    final other = lang == Lang.bn ? area.nameEn : area.nameBn;
    return ListTile(
      title: Text(area.name(lang)),
      subtitle: Text(other),
      enabled: !disabled,
      trailing: isHome
          ? const Icon(Icons.home_rounded)
          : isFollowed
              ? const Icon(Icons.check_rounded)
              : const Icon(Icons.chevron_right_rounded),
      onTap: disabled ? null : () => _pick(area.id),
    );
  }
}

class _SearchHeader extends SliverPersistentHeaderDelegate {
  _SearchHeader({required this.hint, required this.background, required this.onChanged});
  final String hint;
  final Color background;
  final ValueChanged<String> onChanged;

  @override
  double get minExtent => 72;
  @override
  double get maxExtent => 72;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(
      child: ColoredBox(
      color: background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: TextField(
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(hintText: hint, prefixIcon: const Icon(Icons.search_rounded)),
        ),
      ),
      ),
    );
  }

  @override
  bool shouldRebuild(_SearchHeader oldDelegate) => oldDelegate.hint != hint || oldDelegate.background != background;
}
