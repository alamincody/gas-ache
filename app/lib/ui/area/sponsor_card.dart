import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../common/common_widgets.dart';

/// Sponsor ids checked in order. Edit the documents in Firestore `sponsors/`.
const sponsorSlots = ['lpg', 'cooker', 'ips'];

/// Shown on an area screen while its gas is low or out.
class SponsorSlot extends ConsumerWidget {
  const SponsorSlot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Sponsor? sponsor;
    for (final id in sponsorSlots) {
      sponsor = ref.watch(sponsorProvider(id)).value;
      if (sponsor != null) break;
    }
    if (sponsor != null) return _SponsorCard(sponsor: sponsor);
    if (AppConfig.supportEmail.isEmpty) return const SizedBox.shrink();
    return const _AdvertiseCard();
  }
}

class _SponsorCard extends ConsumerWidget {
  const _SponsorCard({required this.sponsor});
  final Sponsor sponsor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final lang = ref.watch(langProvider);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.sponsored.toUpperCase(), style: text.labelSmall?.copyWith(color: scheme.onSurface.withValues(alpha: 0.6), letterSpacing: 0.8)),
            const SizedBox(height: 6),
            Text(sponsor.title(lang), style: text.titleMedium),
            if (sponsor.body(lang).isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(sponsor.body(lang), style: text.bodyMedium),
            ],
            const SizedBox(height: 12),
            OutlinedButton(onPressed: () => openLink(context, sponsor.url), child: Text(sponsor.cta(lang))),
          ],
        ),
      ),
    );
  }
}

class _AdvertiseCard extends StatelessWidget {
  const _AdvertiseCard();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final mail = Uri(scheme: 'mailto', path: AppConfig.supportEmail, query: 'subject=${Uri.encodeComponent('Gas Ache? sponsorship')}');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.storefront_outlined, color: scheme.onSurface.withValues(alpha: 0.7)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.advertiseTitle, style: text.titleSmall),
                const SizedBox(height: 2),
                Text(s.advertiseBody, style: text.bodySmall),
              ],
            ),
          ),
          TextButton(onPressed: () => openLink(context, mail.toString()), child: Text(s.contactUs)),
        ],
      ),
    );
  }
}
