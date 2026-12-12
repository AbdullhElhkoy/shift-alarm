import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'models.dart';
import 'notifications.dart';
import 'rules_tab.dart';
import 'settings_tab.dart';
import 'state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();
  final state = AppState();
  await state.load();
  runApp(App(state));
}

class App extends StatelessWidget {
  final AppState state;
  const App(this.state, {super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'منبه الورديات',
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF00796B)),
      darkTheme: ThemeData(
          useMaterial3: true, brightness: Brightness.dark, colorSchemeSeed: const Color(0xFF00796B)),
      home: HomeScreen(state),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final AppState state;
  const HomeScreen(this.state, {super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await NotificationService.requestPermissions();
      await widget.state.reschedule();
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      ScheduleTab(widget.state, onSetup: () => setState(() => tab = 2)),
      RulesTab(widget.state),
      SettingsTab(widget.state),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('منبه الورديات')),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.calendar_month), label: 'الجدول'),
          NavigationDestination(icon: Icon(Icons.alarm), label: 'التنبيهات'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'الإعدادات'),
        ],
      ),
    );
  }
}

class ScheduleTab extends StatefulWidget {
  final AppState state;
  final VoidCallback onSetup;
  const ScheduleTab(this.state, {super.key, required this.onSetup});

  @override
  State<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<ScheduleTab> {
  late DateTime month;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    month = DateTime(n.year, n.month, 1);
  }

  Widget _cell(DateTime date, DateTime today, AppState s) {
    final st = s.shiftOf(date);
    final isToday = date == today;
    final Color color = st == null ? Colors.grey : shiftColors[st];
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isToday ? color : Colors.transparent, width: 2),
      ),
      alignment: Alignment.center,
      child: Text('${date.day}',
          style: TextStyle(fontWeight: isToday ? FontWeight.bold : FontWeight.normal)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final s = widget.state;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final st = s.shiftOf(today);
        final first = DateTime(month.year, month.month, 1);
        final lead = (first.weekday + 1) % 7;
        final days = DateTime(month.year, month.month + 1, 0).day;
        final up = s.upcoming.take(8).toList();

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: st == null ? Colors.grey : shiftColors[st],
                  child: const Icon(Icons.work, color: Colors.white),
                ),
                title: Text(st == null ? 'حدّد بداية دورتك' : 'اليوم: وردية ${shiftNames[st]}'),
                subtitle: Text(st == null ? 'من الإعدادات اختر تاريخ أول يوم لك' : shiftHours[st]),
                trailing: st == null
                    ? TextButton(onPressed: widget.onSetup, child: const Text('إعداد'))
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(() => month = DateTime(month.year, month.month - 1, 1)),
                ),
                Text('${monthNames[month.month - 1]} ${month.year}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() => month = DateTime(month.year, month.month + 1, 1)),
                ),
              ],
            ),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              children: [
                for (final w in weekdayShort)
                  Center(child: Text(w, style: const TextStyle(fontSize: 11))),
                for (int i = 0; i < lead; i++) const SizedBox(),
                for (int d = 1; d <= days; d++)
                  _cell(DateTime(month.year, month.month, d), today, s),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (int i = 0; i < 4; i++)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 14, height: 14, color: shiftColors[i].withOpacity(0.6)),
                    const SizedBox(width: 4),
                    Text(shiftNames[i], style: const TextStyle(fontSize: 12)),
                  ]),
              ],
            ),
            const SizedBox(height: 16),
            const Text('أقرب التنبيهات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            if (up.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد تنبيهات مجدولة')),
            for (final u in up)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(u.kind == 'alarm'
                    ? Icons.alarm
                    : (u.kind == 'prayer' ? Icons.mosque : Icons.menu_book)),
                title: Text(u.title),
                subtitle: Text(
                    '${weekdayNames[u.when.weekday - 1]} ${u.when.day}/${u.when.month} • ${fmtTime(u.when.hour, u.when.minute)}'),
              ),
          ],
        );
      },
    );
  }
}
