import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../state/providers.dart';
import '../common/common_widgets.dart';

/// Follows an area; when the free slots are used up, offers a rewarded ad
/// for one more slot.
Future<void> followWithUnlock(BuildContext context, WidgetRef ref, String areaId) async {
  final s = S.of(context);
  final controller = ref.read(settingsProvider.notifier);
  if (await controller.follow(areaId)) return;

  final settings = ref.read(settingsProvider);
  if (!context.mounted) return;
  if (!settings.canUnlockSlot) {
    showMessage(context, s.followLimit(settings.maxFollow));
    return;
  }
  final watch = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.followLimit(settings.maxFollow)),
      content: Text(s.unlockSlot),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.continueLabel)),
      ],
    ),
  );
  if (watch != true) return;
  final earned = await ref.read(adsServiceProvider).showRewarded();
  if (!context.mounted) return;
  if (!earned) {
    showMessage(context, s.adNotReady);
    return;
  }
  await controller.addExtraSlot();
  await controller.follow(areaId);
}
