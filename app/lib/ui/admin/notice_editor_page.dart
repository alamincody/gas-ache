import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../data/models.dart';
import '../../data/parsers.dart';
import '../../state/providers.dart';
import '../common/common_widgets.dart';

/// Admin form for typing in an official notice (about 30 seconds per notice).
class NoticeEditorPage extends ConsumerStatefulWidget {
  const NoticeEditorPage({super.key});

  @override
  ConsumerState<NoticeEditorPage> createState() => _NoticeEditorPageState();
}

class _NoticeEditorPageState extends ConsumerState<NoticeEditorPage> {
  final _form = GlobalKey<FormState>();
  final _summaryBn = TextEditingController();
  final _summaryEn = TextEditingController();
  final _url = TextEditingController();
  NoticeSource _source = NoticeSource.titas;
  Utility _utility = Utility.gas;
  final Set<String> _areas = {};
  late DateTime _start;
  late DateTime _end;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _start = DateTime(now.year, now.month, now.day, now.hour + 1);
    _end = _start.add(const Duration(hours: 8));
  }

  @override
  void dispose() {
    _summaryBn.dispose();
    _summaryEn.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _publish() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    if (_areas.isEmpty) {
      showMessage(context, 'Pick at least one area.');
      return;
    }
    if (!_end.isAfter(_start) || _end.difference(_start) > const Duration(days: 7)) {
      showMessage(context, 'End must be after start, within 7 days.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(adminServiceProvider).publishNotice(
            source: _source,
            utility: _utility,
            areaIds: _areas.toList(),
            startsAt: _start,
            endsAt: _end,
            summaryBn: _summaryBn.text,
            summaryEn: _summaryEn.text,
            sourceUrl: _url.text,
          );
      if (!mounted) return;
      showMessage(context, 'Notice published and followers notified.');
      _summaryBn.clear();
      _summaryEn.clear();
      _url.clear();
      setState(_areas.clear);
    } on FirebaseFunctionsException catch (e) {
      if (mounted) showMessage(context, 'Not published: ${e.message ?? e.code}');
    } catch (_) {
      if (mounted) showMessage(context, 'Not published. Check your connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAreas() async {
    final catalog = ref.read(catalogProvider);
    final picked = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final selection = {..._areas};
        return StatefulBuilder(
          builder: (ctx, setSheet) => Column(
            children: [
              Expanded(
                child: ListView(
                  children: [
                    for (final zone in catalog.zones) ...[
                      SectionHeader(zone.nameEn, padding: const EdgeInsets.fromLTRB(20, 12, 20, 4)),
                      for (final a in zone.areas)
                        CheckboxListTile(
                          value: selection.contains(a.id),
                          title: Text('${a.nameEn} · ${a.nameBn}'),
                          onChanged: (v) => setSheet(() => v == true ? selection.add(a.id) : selection.remove(a.id)),
                        ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: selection.length > 20 ? null : () => Navigator.pop(ctx, selection),
                    child: Text(selection.length > 20 ? 'At most 20 areas' : 'Use ${selection.length} areas'),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (picked != null) {
      setState(() => _areas
        ..clear()
        ..addAll(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.forLang(Lang.en);
    final catalog = ref.watch(catalogProvider);
    final notices = ref.watch(noticesProvider(false)).value ?? const <Notice>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Post a notice')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            DropdownButtonFormField<NoticeSource>(
              initialValue: _source,
              decoration: const InputDecoration(labelText: 'Issued by'),
              items: [for (final src in NoticeSource.values) DropdownMenuItem(value: src, child: Text(s.source(src)))],
              onChanged: (v) => setState(() => _source = v ?? _source),
            ),
            const SizedBox(height: 12),
            SegmentedButton<Utility>(
              segments: [for (final u in Utility.values) ButtonSegment(value: u, label: Text(s.utility(u)))],
              selected: {_utility},
              onSelectionChanged: (v) => setState(() => _utility = v.first),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickAreas,
              icon: const Icon(Icons.place_outlined),
              label: Text(_areas.isEmpty ? 'Pick areas' : _areas.map((id) => catalog.nameOf(id, Lang.en)).join(', '), maxLines: 2),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final v = await _pickDateTime(_start);
                      if (v != null) setState(() => _start = v);
                    },
                    child: Text('Starts\n${s.dateTime(_start)}', textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final v = await _pickDateTime(_end);
                      if (v != null) setState(() => _end = v);
                    },
                    child: Text('Ends\n${s.dateTime(_end)}', textAlign: TextAlign.center),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _summaryBn,
              maxLength: 280,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Summary in Bangla (required)'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
            ),
            TextFormField(
              controller: _summaryEn,
              maxLength: 280,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Summary in English (optional)'),
            ),
            TextFormField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Source link (https://…)'),
              validator: (v) => isSafeHttpsUrl((v ?? '').trim()) ? null : 'Must be an https link',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : _publish,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send_rounded),
              label: const Text('Publish and notify followers'),
            ),
            const SectionHeader('Recent notices', padding: EdgeInsets.fromLTRB(4, 28, 4, 8)),
            for (final n in notices.take(15))
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(n.summaryBn, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text('${s.source(n.source)} · ${s.dateTime(n.startsAt)}'),
                trailing: IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () async {
                    final yes = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete this notice?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                        ],
                      ),
                    );
                    if (yes != true) return;
                    try {
                      await ref.read(adminServiceProvider).deleteNotice(n.id);
                    } catch (_) {
                      if (context.mounted) showMessage(context, 'Could not delete.');
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
