import 'package:flutter/material.dart';

import 'features.dart';
import 'models.dart';
import 'plan.dart';
import 'state.dart';

const _h = TextStyle(fontSize: 18, fontWeight: FontWeight.bold);

/// سجل الإجازات: leave from a start date to an end date, with a type and a
/// note, the statistics for the year, and the lock that turns a leave into a
/// record once its last day has passed.
class LeaveScreen extends StatelessWidget {
  final AppState state;
  const LeaveScreen(this.state, {super.key});

  String _d(DateTime d) => '${d.day}/${d.month}/${d.year}';

  Future<void> _edit(BuildContext context, {LeaveEntry? existing}) async {
    final today = DateTime.now();
    var start = existing?.start ?? DateTime(today.year, today.month, today.day);
    var end = existing?.end ?? start;
    var type = existing?.type ?? leaveTypeNames.first;
    final note = TextEditingController(text: existing?.note ?? '');
    String? problem;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'إجازة جديدة' : 'تعديل الإجازة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_available),
                title: const Text('من'),
                subtitle: Text(_d(start)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: dialogContext,
                    initialDate: start,
                    firstDate: DateTime(today.year - 2),
                    lastDate: DateTime(today.year + 3),
                  );
                  if (picked != null) {
                    setDialogState(() {
                      start = picked;
                      if (end.isBefore(start)) end = start;
                    });
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_busy),
                title: const Text('إلى'),
                subtitle: Text(_d(end)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: dialogContext,
                    initialDate: end.isBefore(start) ? start : end,
                    firstDate: start,
                    lastDate: DateTime(today.year + 3),
                  );
                  if (picked != null) setDialogState(() => end = picked);
                },
              ),
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(
                  labelText: 'النوع',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final t in leaveTypeNames)
                    DropdownMenuItem(value: t, child: Text(t)),
                ],
                onChanged: (v) => setDialogState(() => type = v ?? leaveTypeNames.first),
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
              if (problem != null) ...[
                const SizedBox(height: 8),
                Text(problem!, style: TextStyle(color: Theme.of(dialogContext).colorScheme.error)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (end.isBefore(start)) {
                  setDialogState(() => problem = 'تاريخ النهاية قبل البداية');
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    if (saved != true) return;
    state.saveLeave(
      LeaveEntry(
        uid: existing?.uid ?? state.nextUid,
        start: start,
        end: end,
        type: type,
        note: note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('سجل الإجازات')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.beach_access),
        label: const Text('إجازة جديدة'),
      ),
      body: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final year = DateTime.now().year;
          final leaves = [...state.leaves]
            ..sort((a, b) => b.start.compareTo(a.start));
          final byMonth = leaveDaysByMonth(leaves, year);
          final byType = leaveDaysByType(leaves, year);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              const Text('إحصائيات السنة', style: _h),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'أيام الإجازة في $year: ${leaveDaysInYear(leaves, year)} يوم',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      for (final entry in byType.entries)
                        Text('${entry.key}: ${entry.value} يوم'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (var m = 0; m < 12; m++)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: byMonth[m] == 0
                                    ? Theme.of(context).colorScheme.surfaceContainerHighest
                                    : Theme.of(context).colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text('${monthNames[m]}: ${byMonth[m]}'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text('الإجازات المسجلة', style: _h),
              const SizedBox(height: 8),
              if (leaves.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('مفيش إجازات مسجلة. سجّل إجازتك والمنبهات بتقف عليها لوحدها.'),
                  ),
                )
              else
                for (final leave in leaves)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(
                        isLocked(leave, DateTime.now()) ? Icons.lock_outline : Icons.edit_calendar,
                      ),
                      title: Text('${leave.type} • ${leave.days} يوم'),
                      subtitle: Text(
                        [
                          '${_d(leave.start)} ← ${_d(leave.end)}',
                          if (leave.note.isNotEmpty) leave.note,
                          if (isLocked(leave, DateTime.now())) 'مقفولة بعد انتهاء المدة',
                        ].join(' • '),
                      ),
                      trailing: isLocked(leave, DateTime.now())
                          ? null
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'تعديل',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _edit(context, existing: leave),
                                ),
                                IconButton(
                                  tooltip: 'حذف',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => state.removeLeave(leave),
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
