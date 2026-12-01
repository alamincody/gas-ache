import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import 'area_picker_page.dart';

/// First screen: big brand moment and a language choice.
class LanguagePage extends ConsumerWidget {
  const LanguagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final current = ref.watch(langProvider);

    Future<void> choose(Lang lang) async {
      await ref.read(settingsProvider.notifier).setLang(lang);
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AreaPickerPage(mode: AreaPickerMode.onboarding)),
      );
    }

    return Scaffold(
      backgroundColor: Brand.navy,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(20)),
                child: const Icon(Icons.local_fire_department_rounded, color: Brand.flame, size: 44),
              ),
              const SizedBox(height: 28),
              Text('গ্যাস আছে?', style: text.headlineMedium?.copyWith(color: Colors.white)),
              const SizedBox(height: 4),
              Text('Gas Ache?', style: text.titleMedium?.copyWith(color: Colors.white.withValues(alpha: 0.7))),
              const SizedBox(height: 16),
              Text(
                S.forLang(current).tagline,
                style: text.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
              ),
              const Spacer(),
              Text(
                'ভাষা বেছে নিন · Choose language',
                style: text.labelLarge?.copyWith(color: Colors.white.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 12),
              _LangButton(label: 'বাংলা', sub: 'Bangla', onTap: () => choose(Lang.bn), primary: true),
              const SizedBox(height: 12),
              _LangButton(label: 'English', sub: 'ইংরেজি', onTap: () => choose(Lang.en)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LangButton extends StatelessWidget {
  const _LangButton({required this.label, required this.sub, required this.onTap, this.primary = false});
  final String label;
  final String sub;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fg = primary ? Brand.navy : Colors.white;
    return Material(
      color: primary ? Colors.white : Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(AppTheme.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Row(
            children: [
              Flexible(child: Text(label, style: text.titleLarge?.copyWith(color: fg), maxLines: 1)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  sub,
                  style: text.bodyMedium?.copyWith(color: fg.withValues(alpha: 0.6)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}
