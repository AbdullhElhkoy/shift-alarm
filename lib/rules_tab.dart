import 'package:flutter/material.dart';
import 'models.dart';
import 'rule_editor.dart';
import 'state.dart';

class RulesTab extends StatelessWidget {
  final AppState state;
  const RulesTab(this.state, {super.key});

  void _edit(BuildContext c, Rule? r, bool zikr) {
    Navigator.push(
      c,
      MaterialPageRoute(builder: (_) => RuleEditor(state: state, rule: r, isZikr: zikr)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Scaffold(
          floatingActionButton: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FloatingActionButton.small(
                heroTag: 'zikr',
                tooltip: 'إضافة ذكر',
                onPressed: () => _edit(context, null, true),
                child: const Icon(Icons.menu_book),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.extended(
                heroTag: 'alarm',
                onPressed: () => _edit(context, null, false),
                icon: const Icon(Icons.add_alarm),
                label: const Text('منبه جديد'),
              ),
            ],
          ),
          body: state.rules.isEmpty
              ? const Center(child: Text('لا توجد تنبيهات بعد'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 150),
                  itemCount: state.rules.length,
                  itemBuilder: (c, i) {
                    final r = state.rules[i];
                    return Card(
                      child: ListTile(
                        leading: Icon(r.isZikr ? Icons.menu_book : Icons.alarm),
                        title: Text(r.label.isEmpty ? (r.isZikr ? 'ذكر' : 'منبه') : r.label),
                        subtitle: Text(r.describe()),
                        trailing: Switch(
                          value: r.enabled,
                          onChanged: (v) {
                            r.enabled = v;
                            state.upsert(r);
                          },
                        ),
                        onTap: () => _edit(c, r, r.isZikr),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
