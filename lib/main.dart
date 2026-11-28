import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/app_state.dart';
import 'core/native_bridge.dart';
import 'ui/history_page.dart';
import 'ui/home_page.dart';
import 'ui/settings_page.dart';
import 'ui/theme.dart';
import 'ui/tour.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('uz');
  await AppState.instance.init();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const OvozApp());
}

class OvozApp extends StatelessWidget {
  const OvozApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Ovoz',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        home: const Shell(),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    final b = NativeBridge.instance;
    b.openTab.listen(_openTab);
    b.initialTab().then((t) { if (t != null) _openTab(t); });
    Tour.replay = () {
      setState(() => _tab = 0);
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) Tour.show(context); });
    };
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted && _tab == 0) Tour.showIfFirstRun(context);
    });
  }

  void _openTab(String t) {
    if (!mounted) return;
    setState(() => _tab = t == 'history' ? 1 : t == 'settings' ? 2 : 0);
    if (_tab == 1) AppState.instance.refreshHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [HomePage(), HistoryPage(), SettingsPage()]),
      bottomNavigationBar: NavigationBar(
        key: TourKeys.navBar,
        selectedIndex: _tab,
        height: 68,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.mic_none_rounded), selectedIcon: Icon(Icons.mic_rounded), label: 'Asosiy'),
          NavigationDestination(icon: Icon(Icons.history_rounded), selectedIcon: Icon(Icons.history_toggle_off_rounded), label: 'Tarix'),
          NavigationDestination(icon: Icon(Icons.tune_rounded), selectedIcon: Icon(Icons.tune_rounded), label: 'Sozlamalar'),
        ],
      ),
    );
  }
}
