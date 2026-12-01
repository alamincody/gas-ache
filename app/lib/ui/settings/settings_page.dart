import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/strings.dart';
import '../../data/alerts_service.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../admin/admin_login_page.dart';
import '../admin/notice_editor_page.dart';
import '../common/common_widgets.dart';
import '../onboarding/area_picker_page.dart';
import 'follow_actions.dart';

const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

final _permissionProvider = FutureProvider.autoDispose<AlertPermission?>((ref) async {
  final service = ref.watch(alertsServiceProvider);
  return service?.permission();
});

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  int _versionTaps = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final catalog = ref.watch(catalogProvider);
    final lang = settings.lang;
    final permission = ref.watch(_permissionProvider).value;
    final isAdmin = ref.watch(isAdminProvider).value ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          SectionHeader(s.language, padding: const EdgeInsets.fromLTRB(20, 16, 20, 8)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<Lang>(
              segments: const [
                ButtonSegment(value: Lang.bn, label: Text('বাংলা')),
                ButtonSegment(value: Lang.en, label: Text('English')),
              ],
              selected: {lang},
              showSelectedIcon: false,
              onSelectionChanged: (v) => controller.setLang(v.first),
            ),
          ),
          SectionHeader(s.theme, padding: const EdgeInsets.fromLTRB(20, 20, 20, 8)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(value: ThemeMode.system, label: Text(s.themeSystem)),
                ButtonSegment(value: ThemeMode.light, label: Text(s.themeLight)),
                ButtonSegment(value: ThemeMode.dark, label: Text(s.themeDark)),
              ],
              selected: {settings.themeMode},
              showSelectedIcon: false,
              onSelectionChanged: (v) => controller.setTheme(v.first),
            ),
          ),
          SectionHeader(s.homeArea),
          ListTile(
            leading: const Icon(Icons.home_rounded),
            title: Text(catalog.nameOf(settings.homeAreaId ?? '', lang)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AreaPickerPage(mode: AreaPickerMode.changeHome)),
            ),
          ),
          SectionHeader(
            s.followedAreas,
            trailing: Text(s.slotsUsed(settings.followed.length, settings.maxFollow), style: Theme.of(context).textTheme.bodySmall),
          ),
          for (final id in settings.followed.where((a) => a != settings.homeAreaId))
            ListTile(
              leading: const Icon(Icons.place_outlined),
              title: Text(catalog.nameOf(id, lang)),
              trailing: IconButton(
                tooltip: s.unfollow,
                icon: const Icon(Icons.remove_circle_outline_rounded),
                onPressed: () => controller.unfollow(id),
              ),
            ),
          ListTile(
            leading: const Icon(Icons.add_rounded),
            title: Text(s.addArea),
            onTap: () async {
              final picked = await Navigator.of(context).push<String>(
                MaterialPageRoute(builder: (_) => const AreaPickerPage(mode: AreaPickerMode.follow)),
              );
              if (picked != null && context.mounted) await followWithUnlock(context, ref, picked);
            },
          ),
          SectionHeader(s.alerts),
          if (permission == AlertPermission.denied)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: InfoBanner(icon: Icons.notifications_off_outlined, text: s.alertsBlocked),
            )
          else if (permission == AlertPermission.notAsked)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: InfoBanner(
                icon: Icons.notifications_none_rounded,
                text: s.alertsBody,
                action: TextButton(
                  onPressed: () async {
                    await ref.read(alertsServiceProvider)?.requestPermission();
                    ref.invalidate(_permissionProvider);
                  },
                  child: Text(s.openSettings),
                ),
              ),
            ),
          for (final (kind, label) in [
            (AlertKind.gasBack, s.alertGasBack),
            (AlertKind.gasGone, s.alertGasGone),
            (AlertKind.powerCut, s.alertPowerCut),
            (AlertKind.powerBack, s.alertPowerBack),
            (AlertKind.notice, s.alertNotices),
          ])
            SwitchListTile(
              title: Text(label),
              value: settings.alerts.contains(kind),
              onChanged: (on) => controller.setAlert(kind, on),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text(s.alertsAppliesTo, style: Theme.of(context).textTheme.bodySmall),
          ),
          SectionHeader(s.about),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: Text(s.about),
            onTap: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(s.appName),
                content: Text(s.aboutBody),
                actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.ok))],
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(s.privacyPolicy),
            trailing: const Icon(Icons.open_in_new_rounded, size: 18),
            onTap: () => openLink(context, AppConfig.privacyPolicyUrl),
          ),
          if (AppConfig.supportEmail.isNotEmpty) ...[
            ListTile(
              leading: const Icon(Icons.mail_outline_rounded),
              title: Text(s.sendFeedback),
              onTap: () => openLink(context, Uri(scheme: 'mailto', path: AppConfig.supportEmail, query: 'subject=${Uri.encodeComponent('Gas Ache? feedback')}').toString()),
            ),
            ListTile(
              leading: const Icon(Icons.storefront_outlined),
              title: Text(s.advertise),
              onTap: () => openLink(context, Uri(scheme: 'mailto', path: AppConfig.supportEmail, query: 'subject=${Uri.encodeComponent('Gas Ache? sponsorship')}').toString()),
            ),
          ],
          if (isAdmin) ...[
            const SectionHeader('Admin'),
            ListTile(
              leading: const Icon(Icons.edit_note_rounded),
              title: const Text('Post an official notice'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NoticeEditorPage())),
            ),
            ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Sign out of admin'),
              onTap: () => ref.read(adminServiceProvider).signOut(),
            ),
          ],
          ListTile(
            leading: const Icon(Icons.tag_rounded),
            title: Text(s.version),
            trailing: Text(s.n(appVersion)),
            onTap: () {
              // Hidden entry to the admin sign-in: tap the version 7 times.
              if (isAdmin || !ref.read(firebaseReadyProvider)) return;
              if (++_versionTaps >= 7) {
                _versionTaps = 0;
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminLoginPage()));
              }
            },
          ),
        ],
      ),
    );
  }
}
