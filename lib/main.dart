import 'dart:io';

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/app_state.dart';
import 'core/native_bridge.dart';
import 'core/platform.dart';
import 'desktop/desktop_controller.dart';
import 'desktop/overlay_view.dart';
import 'desktop/title_bar.dart';
import 'ui/history_page.dart';
import 'ui/home_page.dart';
import 'ui/settings_page.dart';
import 'ui/setup_wizard.dart';
import 'ui/theme.dart';
import 'ui/tour.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Desktop: one instance only; a second launch (or `ovoz --toggle`) is forwarded to it.
  if (isDesktop && !await DesktopController.claimInstance(args)) exit(0);
  await initializeDateFormatting('uz');
  await AppState.instance.init();
  if (isDesktop) {
    await DesktopController.instance.init(args);
  } else {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  runApp(const OvozApp());
}

/// Whole-app boundary (includes dialogs) for debug screenshots.
final appShotKey = GlobalKey();

class OvozApp extends StatelessWidget {
  const OvozApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Ovoz',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: isDesktop ? const DesktopRoot() : const Shell(),
    builder: (context, child) => RepaintBoundary(key: appShotKey, child: child),
  );
}

/// Desktop: the same window is either the app panel or the transparent overlay.
class DesktopRoot extends StatefulWidget {
  const DesktopRoot({super.key});
  @override
  State<DesktopRoot> createState() => _DesktopRootState();
}

class _DesktopRootState extends State<DesktopRoot> {
  @override
  void initState() {
    super.initState();
    if (kDebugMode) DesktopController.instance.debugCommand = _debug;
  }

  /// Debug-only remote control used to take screenshots for the docs.
  Future<void> _debug(String cmd) async {
    final c = DesktopController.instance;
    final parts = cmd.split(' ');
    switch (parts.first) {
      case 'shot':
        final b =
            appShotKey.currentContext?.findRenderObject()
                as RenderRepaintBoundary?;
        if (b == null) return;
        final img = await b.toImage(
          pixelRatio: View.of(context).devicePixelRatio,
        );
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        await File(parts[1]).writeAsBytes(data!.buffer.asUint8List());
      case 'tab':
        ShellControl.select?.call(int.parse(parts[1]));
      case 'pop':
        final nav = Navigator.of(context);
        if (nav.canPop()) nav.pop();
      case 'panel':
        await c.showPanel();
      case 'bubble':
        await c.enterBubble();
      case 'hide':
        await c.hidePanel();
      case 'wizard':
        ShellControl.wizard?.call(int.parse(parts.length > 1 ? parts[1] : '0'));
      default:
        await c.debugDemo(parts.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DesktopController.instance;
    final panel = Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: Platform.isMacOS ? BorderRadius.circular(12) : null,
        border: Platform.isMacOS
            ? null
            : Border.all(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
              ),
      ),
      clipBehavior: Platform.isMacOS ? Clip.antiAlias : Clip.none,
      child: const Column(
        children: [
          DesktopTitleBar(),
          Expanded(child: Shell()),
        ],
      ),
    );
    return Material(
      type: MaterialType.transparency,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, child) {
          final overlay = c.mode != DeskMode.panel;
          return Stack(
            children: [
              Offstage(
                offstage: overlay,
                child: TickerMode(enabled: !overlay, child: child!),
              ),
              if (overlay) const Positioned.fill(child: OverlayView()),
            ],
          );
        },
        child: panel,
      ),
    );
  }
}

/// Debug hooks into the shell (screenshots).
class ShellControl {
  static void Function(int tab)? select;
  static void Function(int page)? wizard;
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
    b.initialTab().then((t) {
      if (t != null) _openTab(t);
    });
    ShellControl.select = _select;
    ShellControl.wizard = (page) {
      SetupWizard.debugStartPage = page;
      SetupWizard.show(context);
    };
    Tour.replay = () {
      setState(() => _tab = 0);
      WidgetsBinding.instance.addPostFrameCallback((_) => _guide(force: true));
    };
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (mounted) _guide();
    });
  }

  /// First run: setup wizard (API key, permissions, shortcut), then the spotlight tour on phones.
  Future<void> _guide({bool force = false}) async {
    if (!mounted) return;
    final showed = force
        ? await SetupWizard.show(context)
        : await SetupWizard.showIfFirstRun(context);
    if (!mounted || isDesktop) return;
    if (force || showed) {
      setState(() => _tab = 0);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted) await Tour.show(context);
    } else {
      await Tour.showIfFirstRun(context);
    }
  }

  void _openTab(String t) {
    if (!mounted) return;
    setState(
      () => _tab = t == 'history'
          ? 1
          : t == 'settings'
          ? 2
          : 0,
    );
    if (_tab == 1) AppState.instance.refreshHistory();
  }

  void _select(int i) {
    setState(() => _tab = i);
    if (i == 1) AppState.instance.refreshHistory();
  }

  static const _items = [
    (Icons.mic_none_rounded, Icons.mic_rounded, 'Asosiy'),
    (Icons.history_rounded, Icons.history_toggle_off_rounded, 'Tarix'),
    (Icons.tune_rounded, Icons.tune_rounded, 'Sozlamalar'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = IndexedStack(
      index: _tab,
      children: const [HomePage(), HistoryPage(), SettingsPage()],
    );
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 640;
        if (wide) {
          // Desktop / tablet: sidebar + centred content.
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _tab,
                  onDestinationSelected: _select,
                  labelType: NavigationRailLabelType.all,
                  minWidth: 84,
                  groupAlignment: -0.9,
                  destinations: [
                    for (final (icon, selected, label) in _items)
                      NavigationRailDestination(
                        icon: Icon(icon),
                        selectedIcon: Icon(selected),
                        label: Text(label),
                      ),
                  ],
                ),
                VerticalDivider(
                  width: 1,
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: pages,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        return Scaffold(
          body: pages,
          bottomNavigationBar: NavigationBar(
            key: TourKeys.navBar,
            selectedIndex: _tab,
            height: 68,
            onDestinationSelected: _select,
            destinations: [
              for (final (icon, selected, label) in _items)
                NavigationDestination(
                  icon: Icon(icon),
                  selectedIcon: Icon(selected),
                  label: label,
                ),
            ],
          ),
        );
      },
    );
  }
}
