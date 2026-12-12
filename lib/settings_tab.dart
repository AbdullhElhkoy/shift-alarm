import 'package:flutter/material.dart';
import 'leave_screen.dart';
import 'models.dart';
import 'notifications.dart';
import 'prayer.dart';
import 'reminders_screen.dart';
import 'sound.dart';
import 'state.dart';

const _h = TextStyle(fontSize: 18, fontWeight: FontWeight.bold);

class SettingsTab extends StatelessWidget {
  final AppState state;
  const SettingsTab(this.state, {super.key});

  void _snack(BuildContext c, String m) {
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final s = state;
        final sd = s.startDate;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('نظام الورديات', style: _h),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: s.team,
              decoration: const InputDecoration(
                  labelText: 'ورديتك (للتسمية فقط)', border: OutlineInputBorder()),
              items: [
                for (final t in ['A', 'B', 'C', 'D'])
                  DropdownMenuItem(value: t, child: Text('وردية $t')),
              ],
              onChanged: (v) => s.change(() => s.team = v ?? 'A'),
            ),
            const SizedBox(height: 4),
            const Text(
              'اختر أي يوم تعرف وردية ذلك اليوم بالضبط، والتطبيق يكمل الدورة (يومان × 4) تلقائيًا.',
              style: TextStyle(fontSize: 12),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: const Text('تاريخ اليوم المرجعي'),
              subtitle: Text(sd == null ? 'لم يُحدد' : '${sd.day}/${sd.month}/${sd.year}'),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: sd ?? DateTime.now(),
                  firstDate: DateTime(2024),
                  lastDate: DateTime(2035),
                );
                if (d != null) s.change(() => s.startDate = d);
              },
            ),
            DropdownButtonFormField<int>(
              value: s.startShift,
              decoration: const InputDecoration(
                  labelText: 'وردية ذلك اليوم', border: OutlineInputBorder()),
              items: [
                for (int i = 0; i < 4; i++) DropdownMenuItem(value: i, child: Text(shiftNames[i])),
              ],
              onChanged: (v) => s.change(() => s.startShift = v ?? 0),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: s.startDay,
              decoration: const InputDecoration(
                  labelText: 'هو اليوم كام من اليومين؟', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 0, child: Text('اليوم الأول')),
                DropdownMenuItem(value: 1, child: Text('اليوم الثاني')),
              ],
              onChanged: (v) => s.change(() => s.startDay = v ?? 0),
            ),
            const Divider(height: 32),
            const Text('سلوك المنبه', style: _h),
            DropdownButtonFormField<int>(
              value: s.alarm.snoozeMinutes,
              decoration: const InputDecoration(
                  labelText: 'مدة الغفوة ( snooze )', border: OutlineInputBorder()),
              items: [
                for (final m in [0, 5, 10, 15, 30])
                  DropdownMenuItem(
                    value: m,
                    child: Text(m == 0 ? 'بدون غفوة' : '$m دقائق'),
                  ),
              ],
              onChanged: (v) => s.change(() => s.alarm.snoozeMinutes = v ?? 0),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: s.alarm.repeats,
              decoration: const InputDecoration(
                  labelText: 'كام مرة يفضل يرن بعد كده؟', border: OutlineInputBorder()),
              items: [
                for (final r in [0, 1, 2, 3, 5])
                  DropdownMenuItem(
                    value: r,
                    child: Text(r == 0 ? 'مرة واحدة وخلاص' : (r == 1 ? 'مرة كمان' : '$r مرات كمان')),
                  ),
              ],
              onChanged: (v) => s.change(() => s.alarm.repeats = v ?? 0),
            ),
            const SizedBox(height: 4),
            const Text(
              'الغفوة بتتجدول كإشعار تالي، يعني بتشتغل والتطبيق مقفول. العدد ده لكل منبه لوحده.',
              style: TextStyle(fontSize: 12),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.music_note),
              title: const Text('نغمة المنبه'),
              subtitle: Text(s.alarm.soundLabel),
              trailing: const Icon(Icons.chevron_left),
              onTap: () async {
                if (!SoundPicker.isSupported) {
                  _snack(context, 'اختيار النغمة متاح على أندرويد بس');
                  return;
                }
                final uri = await SoundPicker.pick(current: s.alarm.soundUri);
                if (uri == null) return;
                s.change(() => s.alarm.soundUri = uri);
                if (context.mounted) _snack(context, 'اتحفظت النغمة، وأعدنا جدولة المنبهات');
              },
            ),
            if (s.alarm.soundUri != null)
              TextButton.icon(
                onPressed: () => s.change(() => s.alarm.soundUri = null),
                icon: const Icon(Icons.settings_backup_restore),
                label: const Text('رجّع نغمة المنبه الافتراضية'),
              ),
            const Divider(height: 32),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.notifications_active_outlined),
              title: const Text('تذكيرات'),
              subtitle: Text('${s.reminders.length} تذكير'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => RemindersScreen(s)),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.beach_access),
              title: const Text('سجل الإجازات'),
              subtitle: Text('${s.leaves.length} إجازة مسجلة'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => LeaveScreen(s)),
              ),
            ),
            const Divider(height: 32),
            const Text('مواقيت الصلاة', style: _h),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تنبيه الصلاة'),
              value: s.prayerEnabled,
              onChanged: (v) => s.change(() => s.prayerEnabled = v),
            ),
            DropdownButtonFormField<int>(
              value: s.cityIndex,
              decoration: const InputDecoration(labelText: 'المدينة', border: OutlineInputBorder()),
              items: [
                for (int i = 0; i < cities.length; i++)
                  DropdownMenuItem(value: i, child: Text(cities[i].name)),
              ],
              onChanged: (v) => s.change(() => s.cityIndex = v ?? 0),
            ),
            const SizedBox(height: 8),
            const Text('التنبيه قبل الأذان بـ'),
            Wrap(
              spacing: 6,
              children: [
                for (final m in [0, 5, 10, 15, 30])
                  ChoiceChip(
                    label: Text(m == 0 ? 'عند الأذان' : '$m د'),
                    selected: s.prayerBefore == m,
                    onSelected: (_) => s.change(() => s.prayerBefore = m),
                  ),
              ],
            ),
            for (int i = 0; i < 5; i++)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('صلاة ${prayerAr[i]}'),
                value: s.prayerOn[i],
                onChanged: (v) => s.change(() => s.prayerOn[i] = v),
              ),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('تحديث المواقيت من الإنترنت'),
              onPressed: () async {
                await PrayerService.clearCache();
                await s.reschedule();
                if (context.mounted) _snack(context, s.status);
              },
            ),
            const Divider(height: 32),
            const Text('أدوات', style: _h),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: () async {
                try {
                  await NotificationService.requestPermissions();
                  await NotificationService.test();
                  if (context.mounted) _snack(context, 'هيرن بعد 10 ثواني، اقفل الشاشة وجرّب');
                } catch (e) {
                  if (context.mounted) _snack(context, 'خطأ: $e');
                }
              },
              child: const Text('اختبار منبه بعد 10 ثواني'),
            ),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: () async {
                await NotificationService.requestPermissions();
                await s.reschedule();
                if (context.mounted) _snack(context, s.status);
              },
              child: const Text('طلب الصلاحيات وإعادة الجدولة'),
            ),
            const SizedBox(height: 12),
            Text(s.status.isEmpty ? '' : s.status),
            const SizedBox(height: 12),
            const Text(
              'مهم: من إعدادات الهاتف > التطبيقات > منبه الورديات > البطارية، اختر "غير مقيّد" '
              'عشان المنبهات تشتغل مع قفل الشاشة. والتطبيق يجدول 14 يوم قدّام، فافتحه مرة كل أسبوع على الأقل.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        );
      },
    );
  }
}
