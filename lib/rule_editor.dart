import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'azkar.dart';
import 'models.dart';
import 'state.dart';

class RuleEditor extends StatefulWidget {
  final AppState state;
  final Rule? rule;
  final bool isZikr;
  const RuleEditor({super.key, required this.state, this.rule, required this.isZikr});

  @override
  State<RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<RuleEditor> {
  late Rule r;
  late TextEditingController label;
  late TextEditingController body;
  late TextEditingController mins;
  late bool before;
  late int amount;

  @override
  void initState() {
    super.initState();
    r = widget.rule != null
        ? Rule.fromJson(widget.rule!.toJson())
        : Rule(
            uid: DateTime.now().millisecondsSinceEpoch,
            isZikr: widget.isZikr,
            label: widget.isZikr ? azkar[0].title : '',
            body: widget.isZikr ? azkar[0].text : '',
          );
    label = TextEditingController(text: r.label);
    body = TextEditingController(text: r.body);
    before = r.offset <= 0;
    amount = r.offset.abs();
    mins = TextEditingController(text: '$amount');
  }

  @override
  void dispose() {
    label.dispose();
    body.dispose();
    mins.dispose();
    super.dispose();
  }

  void _save() {
    r.label = label.text.trim();
    r.body = body.text.trim();
    r.offset = before ? -amount : amount;
    if (r.relative) r.shifts.remove(3);
    if (r.shifts.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('اختر وردية واحدة على الأقل')));
      return;
    }
    widget.state.upsert(r);
    Navigator.pop(context);
  }

  void _delete() {
    widget.state.remove(widget.rule!);
    Navigator.pop(context);
  }

  String _summary() {
    final t = Rule.fromJson(r.toJson());
    t.offset = before ? -amount : amount;
    return t.describe();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.rule == null ? (r.isZikr ? 'ذكر جديد' : 'منبه جديد') : 'تعديل'),
        actions: [
          if (widget.rule != null) IconButton(icon: const Icon(Icons.delete), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: label,
            decoration: const InputDecoration(labelText: 'الاسم', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          if (r.isZikr) ...[
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(
                  labelText: 'اختر ذكرًا جاهزًا', border: OutlineInputBorder()),
              items: [
                for (int i = 0; i < azkar.length; i++)
                  DropdownMenuItem(value: i, child: Text(azkar[i].title)),
              ],
              onChanged: (i) {
                if (i == null) return;
                setState(() {
                  label.text = azkar[i].title;
                  body.text = azkar[i].text;
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: body,
              maxLines: 5,
              decoration: const InputDecoration(
                  labelText: 'نص الذكر (تقدر تكتب نص خاص بيك)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
          ],
          const Text('التوقيت', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('نسبي للوردية')),
              ButtonSegment(value: false, label: Text('وقت ثابت')),
            ],
            selected: {r.relative},
            onSelectionChanged: (s) => setState(() {
              r.relative = s.first;
              if (r.relative) r.shifts.remove(3);
            }),
          ),
          const SizedBox(height: 12),
          if (r.relative) ...[
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('بداية الوردية')),
                ButtonSegment(value: false, label: Text('نهاية الوردية')),
              ],
              selected: {r.fromStart},
              onSelectionChanged: (s) => setState(() => r.fromStart = s.first),
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('قبل')),
                ButtonSegment(value: false, label: Text('بعد')),
              ],
              selected: {before},
              onSelectionChanged: (s) => setState(() => before = s.first),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final m in [0, 30, 60, 90, 120, 180])
                  ChoiceChip(
                    label: Text(m == 0 ? 'بالضبط' : fmtDuration(m)),
                    selected: amount == m,
                    onSelected: (_) => setState(() {
                      amount = m;
                      mins.text = '$m';
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: mins,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                  labelText: 'أو اكتب عدد الدقائق', border: OutlineInputBorder()),
              onChanged: (v) => setState(() => amount = int.tryParse(v) ?? 0),
            ),
          ] else
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.access_time),
              title: Text('الوقت: ${fmtTime(r.hour, r.minute)}'),
              onTap: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(hour: r.hour, minute: r.minute),
                );
                if (t != null) {
                  setState(() {
                    r.hour = t.hour;
                    r.minute = t.minute;
                  });
                }
              },
            ),
          const SizedBox(height: 16),
          const Text('تنطبق على', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (int i = 0; i < 4; i++)
                FilterChip(
                  label: Text(shiftNames[i]),
                  selected: r.shifts.contains(i),
                  onSelected: (r.relative && i == 3)
                      ? null
                      : (v) => setState(() {
                            if (v) {
                              r.shifts.add(i);
                            } else {
                              r.shifts.remove(i);
                            }
                          }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Text(_summary()))),
          const SizedBox(height: 12),
          FilledButton(onPressed: _save, child: const Text('حفظ')),
        ],
      ),
    );
  }
}
