import 'package:flutter/material.dart';

import 'features.dart';
import 'models.dart';
import 'state.dart';

const _h = TextStyle(fontSize: 18, fontWeight: FontWeight.bold);

/// One-off reminders: a title, a time, an optional note. Not shift alarms.
class RemindersScreen extends StatelessWidget {
  final AppState state;
  const RemindersScreen(this.state, {super.key});

  Future<void> _edit(BuildContext context, {Reminder? existing}) async {
    final title = TextEditingController(text: existing?.title ?? '');
    final note = TextEditingController(text: existing?.note ?? '');
    var time = TimeOfDay(hour: existing?.hour ?? 9, minute: existing?.minute ?? 0);

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'تذكير جديد' : 'تعديل التذكير'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(
                  labelText: 'العنوان',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: const Text('الوقت'),
                subtitle: Text(fmtTime(time.hour, time.minute)),
                onTap: () async {
                  final picked =
                      await showTimePicker(context: dialogContext, initialTime: time);
                  if (picked != null) setDialogState(() => time = picked);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    if (saved != true) return;
    if (title.text.trim().isEmpty) return;
    state.upsertReminder(
      Reminder(
        uid: existing?.uid ?? state.nextUid,
        title: title.text.trim(),
        note: note.text.trim(),
        hour: time.hour,
        minute: time.minute,
        enabled: existing?.enabled ?? true,
        // a new time arms the reminder again
        done: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تذكيرات')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add_alarm),
        label: const Text('تذكير جديد'),
      ),
      body: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final list = state.reminders;
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('مفيش تذكيرات لسه. اضغط الزر تحت وتضيف أول واحد.'),
              ),
            );
          }
          final sorted = [...list]
            ..sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              const Text('التذكيرات المتكررة كل يوم', style: _h),
              const SizedBox(height: 4),
              const Text(
                'كل تذكير بيرن مرة واحدة في ميعاده، وبعد كده يبقى خلص. عدّل الوقت لو عايزه يرن تاني.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              for (final reminder in sorted)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.notifications_active_outlined),
                    title: Text(reminder.title),
                    subtitle: Text(
                      [
                        fmtTime(reminder.hour, reminder.minute),
                        if (reminder.done) 'خلص',
                        if (reminder.note.isNotEmpty) reminder.note,
                      ].join(' • '),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: reminder.enabled,
                          onChanged: (on) {
                            reminder.enabled = on;
                            state.upsertReminder(reminder);
                          },
                        ),
                        IconButton(
                          tooltip: 'تعديل',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _edit(context, existing: reminder),
                        ),
                        IconButton(
                          tooltip: 'حذف',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => state.removeReminder(reminder),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
