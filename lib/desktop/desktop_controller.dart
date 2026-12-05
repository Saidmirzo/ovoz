import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../core/app_state.dart';
import '../core/history.dart';
import '../core/recorder.dart';
import 'desktop_bridge.dart';

/// What the single app window currently shows.
enum DeskMode {
  /// The normal app window (home / history / settings).
  panel,

  /// Small always-on-top floating button, or the recording overlay next to the text cursor.
  overlay,

  /// Nothing on screen; Ovoz lives in the tray / menu bar and listens for the shortcut.
  hidden,
}

enum OverlayPhase { idle, recording, loading, result }

/// Desktop (macOS / Windows / Linux) behaviour: window modes, tray, global shortcut and the
/// "record → transcribe → paste where the cursor was" flow.
class DesktopController extends ChangeNotifier
    with WindowListener, TrayListener {
  DesktopController._();
  static final instance = DesktopController._();

  static const ipcPort = 47653;
  static const panelSize = Size(900, 660);
  static const panelMinSize = Size(420, 560);
  static const bubbleWindow = 76.0;
  static const activeSize = Size(460, 330);
  static const _bubblePrefKey = 'ovoz_desk_bubble';

  final bridge = DesktopBridge.instance;
  final _rec = VoiceRecorder();
  AppState get app => AppState.instance;

  DeskMode mode = DeskMode.panel;

  /// Overlay window enlarged for recording / loading / result.
  bool expanded = false;
  OverlayPhase phase = OverlayPhase.idle;
  double level = 0;
  DateTime? recStart;
  bool holdMode = false;
  HistoryEntry? result;
  bool pasted = false;

  /// Paste was wanted but not possible (no permission / Wayland) — the card tells the user to press Ctrl+V.
  bool pasteFailed = false;
  String? notice;

  /// Bubble centre inside the current window.
  Offset bubbleLocal = const Offset(bubbleWindow / 2, bubbleWindow / 2);
  bool cardBelow = true;
  bool cardRight = true;
  bool dragging = false;
  bool overClose = false;

  /// macOS Accessibility permission (paste + caret). Always true elsewhere.
  bool trusted = true;
  bool wayland = false;
  String? hotkeyError;

  HotKey? _hotKey;
  HotKey get hotKey => _hotKey ?? defaultHotKey();
  // `modifiers` must be a list, never null: the macOS (`as! Array`) and Windows (`std::get`)
  // plugins crash the whole app on a null list — that closed Ovoz as soon as recording began.
  final _esc = HotKey(
    key: PhysicalKeyboardKey.escape,
    modifiers: const [],
    scope: HotKeyScope.system,
  );
  bool _escRegistered = false;

  final _inAppToggle = StreamController<void>.broadcast();

  /// The shortcut was pressed while the app window itself has focus: the home page records instead.
  Stream<void> get inAppToggle => _inAppToggle.stream;

  static ServerSocket? _server;

  /// Debug builds only: `echo "debug <cmd>" | nc 127.0.0.1 47653` (screenshots / UI tests).
  void Function(String cmd)? debugCommand;
  Timer? _hideTimer;
  Timer? _clock;
  Offset? _bubblePos;
  Rect? _panelBounds;
  bool _returnToPanel = false;
  bool _targetCaptured = false;
  List<Display> _displays = const [];
  Offset? _dragGrab;
  bool _dragBusy = false;
  bool _lastBubbleSetting = true;
  Map<String, dynamic>? _lastHotkeySetting;

  /// Global shortcuts repeat while held (Carbon hot keys on macOS, RegisterHotKey on Windows,
  /// keybinder on Linux): every repeat used to toggle again and close the overlay at once.
  DateTime _lastHotkeyEvent = DateTime(0);
  bool _hotkeyHeld = false;
  static const _repeatWindow = Duration(milliseconds: 650);

  /// start()/stop() are in progress: further toggles are ignored until they finish.
  bool _busy = false;

  // ------------------------------------------------------------------ startup

  /// Single instance: returns false when Ovoz already runs (the request was forwarded to it).
  static Future<bool> claimInstance(List<String> args) async {
    try {
      _server = await ServerSocket.bind(InternetAddress.loopbackIPv4, ipcPort);
      return true;
    } catch (_) {
      try {
        final s = await Socket.connect(
          InternetAddress.loopbackIPv4,
          ipcPort,
          timeout: const Duration(seconds: 1),
        );
        s.write(args.contains('--toggle') ? 'toggle\n' : 'show\n');
        await s.flush();
        await s.close();
        return false;
      } catch (_) {
        return true; // port taken by something else: just run without IPC
      }
    }
  }

  Future<void> init(List<String> args) async {
    await windowManager.ensureInitialized();
    windowManager.addListener(this);
    trayManager.addListener(this);
    _server?.listen(_onClient);
    bridge.events.listen((e) {
      if (e == 'reopen') showPanel();
    });

    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_bubblePrefKey);
    if (saved != null) {
      try {
        final j = jsonDecode(saved) as Map<String, dynamic>;
        _bubblePos = Offset(
          (j['x'] as num).toDouble(),
          (j['y'] as num).toDouble(),
        );
      } catch (_) {}
    }

    final startHidden = args.contains('--hidden');
    const options = WindowOptions(
      size: panelSize,
      minimumSize: panelMinSize,
      center: true,
      backgroundColor: Colors.transparent,
      titleBarStyle: TitleBarStyle.hidden,
      windowButtonVisibility: false,
      title: 'Ovoz',
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      if (!Platform.isMacOS) await windowManager.setAsFrameless();
      await windowManager.setPreventClose(true);
      if (!startHidden) {
        await windowManager.show();
        await windowManager.focus();
      }
    });

    final s = app.settings.value;
    _lastBubbleSetting = s.desktopBubble;
    _lastHotkeySetting = s.hotkey;
    app.settings.addListener(_onSettings);

    trusted = await bridge.isTrusted();
    wayland = await bridge.isWayland();
    await registerHotKey();
    await _setupTray();
    if (startHidden) {
      s.desktopBubble ? await enterBubble() : await _hideAll();
    }
    if (args.contains('--toggle')) unawaited(toggle());
  }

  void _onClient(Socket s) {
    s.listen(
      (data) {
        final cmd = utf8.decode(data, allowMalformed: true).trim();
        if (kDebugMode && debugCommand != null && cmd.startsWith('debug ')) {
          debugCommand!(cmd.substring(6));
          return;
        }
        if (cmd == 'toggle') {
          _onShortcut();
        } else {
          showPanel();
        }
      },
      onDone: s.destroy,
      onError: (_) => s.destroy(),
      cancelOnError: true,
    );
  }

  void _onSettings() {
    final s = app.settings.value;
    if (s.desktopBubble != _lastBubbleSetting) {
      _lastBubbleSetting = s.desktopBubble;
      if (phase == OverlayPhase.idle) {
        if (!s.desktopBubble && mode == DeskMode.overlay) _hideAll();
        if (s.desktopBubble && mode == DeskMode.hidden) enterBubble();
      }
      _updateTrayMenu();
    }
    if (!mapEquals(s.hotkey, _lastHotkeySetting)) {
      _lastHotkeySetting = s.hotkey;
      registerHotKey();
    }
  }

  Future<void> refreshTrust({bool prompt = false}) async {
    trusted = await bridge.isTrusted(prompt: prompt);
    notifyListeners();
  }

  // ------------------------------------------------------------------ shortcut

  static HotKey defaultHotKey() => HotKey(
    key: PhysicalKeyboardKey.space,
    modifiers: Platform.isMacOS
        ? [HotKeyModifier.control, HotKeyModifier.shift]
        : [HotKeyModifier.control, HotKeyModifier.alt],
    scope: HotKeyScope.system,
  );

  HotKey _configuredHotKey() {
    final j = app.settings.value.hotkey;
    if (j == null) return defaultHotKey();
    try {
      final h = HotKey.fromJson(j);
      return HotKey(
        key: h.key,
        modifiers: h.modifiers ?? const [],
        scope: HotKeyScope.system,
      );
    } catch (_) {
      return defaultHotKey();
    }
  }

  Future<void> registerHotKey() async {
    final old = _hotKey;
    if (old != null) {
      try {
        await hotKeyManager.unregister(old);
      } catch (_) {}
    }
    final hk = _configuredHotKey();
    _hotKey = hk;
    try {
      await hotKeyManager.register(
        hk,
        keyDownHandler: (_) => _onShortcut(),
        keyUpHandler: (_) => _hotkeyHeld = false,
      );
      hotkeyError = null;
    } catch (e) {
      hotkeyError =
          'Yorliqni ro‘yxatdan o‘tkazib bo‘lmadi — boshqa dastur band qilgan bo‘lishi mumkin.';
    }
    await _updateTrayMenu();
    notifyListeners();
  }

  Future<void> _registerEsc() async {
    if (_escRegistered) return;
    try {
      await hotKeyManager.register(_esc, keyDownHandler: (_) => cancel());
      _escRegistered = true;
    } catch (_) {}
  }

  Future<void> _unregisterEsc() async {
    if (!_escRegistered) return;
    _escRegistered = false;
    try {
      await hotKeyManager.unregister(_esc);
    } catch (_) {}
  }

  /// Global shortcut / `ovoz --toggle`. Auto-repeat events of a held shortcut arrive every
  /// ~30–80 ms, so a press that follows the previous event too closely is the same press.
  /// macOS also reports key-up, which re-arms the shortcut at once (quick double taps work).
  void _onShortcut() {
    final now = DateTime.now();
    final gap = now.difference(_lastHotkeyEvent);
    _lastHotkeyEvent = now;
    if (_hotkeyHeld && gap < _repeatWindow) return;
    _hotkeyHeld = true;
    toggle();
  }

  // ------------------------------------------------------------------ tray

  Future<void> _setupTray() async {
    try {
      if (Platform.isWindows) {
        await trayManager.setIcon('assets/tray/tray.ico');
      } else if (Platform.isMacOS) {
        await trayManager.setIcon('assets/tray/tray_mac.png', isTemplate: true);
      } else {
        await trayManager.setIcon('assets/tray/tray.png');
      }
      if (!Platform.isLinux)
        await trayManager.setToolTip('Ovoz — ${hotkeyLabel(hotKey)}');
      await _updateTrayMenu();
    } catch (_) {}
  }

  Future<void> _updateTrayMenu() async {
    try {
      await trayManager.setContextMenu(
        Menu(
          items: [
            MenuItem(key: 'open', label: 'Ovozni ochish'),
            MenuItem(key: 'record', label: 'Yozish  (${hotkeyLabel(hotKey)})'),
            MenuItem.checkbox(
              key: 'bubble',
              label: 'Suzuvchi tugma',
              checked: app.settings.value.desktopBubble,
            ),
            MenuItem.separator(),
            MenuItem(key: 'quit', label: 'Chiqish'),
          ],
        ),
      );
    } catch (_) {}
  }

  @override
  void onTrayIconMouseDown() {
    if (Platform.isWindows) {
      showPanel();
    } else {
      trayManager.popUpContextMenu();
    }
  }

  @override
  void onTrayIconRightMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'open':
        showPanel();
      case 'record':
        toggle();
      case 'bubble':
        app.settings.update((s) => s.copyWith(desktopBubble: !s.desktopBubble));
      case 'quit':
        quit();
    }
  }

  // ------------------------------------------------------------------ window modes

  @override
  void onWindowClose() {
    if (mode == DeskMode.panel) hidePanel();
  }

  Future<void> showPanel({bool activate = true}) async {
    if (phase != OverlayPhase.idle) return;
    _cancelHide();
    final wasPanel = mode == DeskMode.panel;
    mode = DeskMode.panel;
    expanded = false;
    notifyListeners();
    if (!wasPanel) {
      await windowManager.hide();
      await bridge.setOverlay(false);
      await windowManager.setAlwaysOnTop(false);
      await windowManager.setSkipTaskbar(false);
      await windowManager.setHasShadow(true);
      await windowManager.setResizable(true);
      await windowManager.setMinimumSize(panelMinSize);
      final b = _panelBounds;
      if (b != null) {
        await windowManager.setBounds(b);
      } else {
        await windowManager.setSize(panelSize);
        await windowManager.center();
      }
    }
    await bridge.setDockIcon(true);
    if (activate) {
      await windowManager.show();
      await windowManager.focus();
      await bridge.activate();
    } else {
      await bridge.showInactive();
    }
  }

  /// Close button / ⌘W: keep running as the floating button (or in the tray).
  Future<void> hidePanel() async {
    if (mode == DeskMode.panel) _panelBounds = await windowManager.getBounds();
    if (app.settings.value.desktopBubble) {
      await enterBubble();
    } else {
      await _hideAll();
    }
  }

  Future<void> _hideAll() async {
    mode = DeskMode.hidden;
    expanded = false;
    notifyListeners();
    await windowManager.hide();
    await bridge.setDockIcon(false);
  }

  Future<void> _prepareOverlayWindow() async {
    if (mode == DeskMode.panel) _panelBounds = await windowManager.getBounds();
    await windowManager.hide();
    mode = DeskMode.overlay;
    await windowManager.setMinimumSize(Size.zero);
    await windowManager.setResizable(false);
    await windowManager.setHasShadow(false);
    await windowManager.setSkipTaskbar(true);
    await windowManager.setAlwaysOnTop(true);
    await bridge.setOverlay(true);
    await bridge.setDockIcon(false);
  }

  /// Small floating button at the screen edge.
  Future<void> enterBubble() async {
    _cancelHide();
    if (mode != DeskMode.overlay) await _prepareOverlayWindow();
    mode = DeskMode.overlay;
    expanded = false;
    phase = OverlayPhase.idle;
    bubbleLocal = const Offset(bubbleWindow / 2, bubbleWindow / 2);
    notifyListeners();
    final pos = _bubblePos ?? await _defaultBubblePos();
    await windowManager.setBounds(
      Rect.fromLTWH(pos.dx, pos.dy, bubbleWindow, bubbleWindow),
    );
    await bridge.showInactive();
  }

  Future<Offset> _defaultBubblePos() async {
    final d = await screenRetriever.getPrimaryDisplay();
    final area = _area(d);
    return Offset(area.right - bubbleWindow - 6, area.top + area.height * 0.55);
  }

  Rect _area(Display d) {
    final pos = d.visiblePosition ?? Offset.zero;
    final size = d.visibleSize ?? d.size;
    return pos & size;
  }

  Future<Rect> _workAreaFor(Offset p) async {
    try {
      _displays = await screenRetriever.getAllDisplays();
    } catch (_) {}
    for (final d in _displays) {
      final r = _area(d);
      if (r.inflate(1).contains(p)) return r;
    }
    if (_displays.isNotEmpty) return _area(_displays.first);
    return const Rect.fromLTWH(0, 0, 1280, 800);
  }

  Future<void> quit() async {
    try {
      await hotKeyManager.unregisterAll();
      await trayManager.destroy();
      await _server?.close();
      await windowManager.setPreventClose(false);
      await windowManager.destroy();
    } finally {
      exit(0);
    }
  }

  // ------------------------------------------------------------------ recording flow

  /// Shortcut, tray, bubble tap or `ovoz --toggle`.
  Future<void> toggle({bool fromBubble = false}) async {
    if (_busy) return;
    if (phase == OverlayPhase.recording) {
      // A stop right after the start is never intended (stray repeat / double click).
      final t = recStart;
      if (t != null &&
          DateTime.now().difference(t) < const Duration(milliseconds: 350)) {
        return;
      }
      return stop();
    }
    if (phase == OverlayPhase.loading) return;
    if (!fromBubble &&
        mode == DeskMode.panel &&
        await windowManager.isFocused()) {
      _inAppToggle.add(null);
      return;
    }
    await start(fromBubble: fromBubble);
  }

  Future<void> start({bool fromBubble = false, bool hold = false}) async {
    if (_busy ||
        phase == OverlayPhase.recording ||
        phase == OverlayPhase.loading) {
      return;
    }
    _busy = true;
    try {
      await _start(fromBubble: fromBubble, hold: hold);
    } finally {
      _busy = false;
    }
  }

  Future<void> _start({required bool fromBubble, required bool hold}) async {
    _cancelHide();
    _targetCaptured = await bridge.captureTarget();
    final s = app.settings.value;

    Offset? anchor;
    if (!fromBubble && s.nearCursor) {
      final dpr = ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
      final c = await bridge.caretRect(dpr);
      if (c != null) {
        // Just below the text cursor, so the overlay never covers what is being typed.
        anchor = c.isCaret
            ? Offset(c.rect.left + 22, c.rect.bottom + 34)
            : Offset(c.rect.left + 36, c.rect.bottom + 34);
      }
    }
    if (anchor == null && mode == DeskMode.overlay && !expanded) {
      final pos = await windowManager.getPosition();
      anchor = pos + bubbleLocal;
    }
    if (anchor == null) {
      final p = await screenRetriever.getCursorScreenPoint();
      anchor = p + const Offset(28, 28);
    }

    if (!await _rec.hasPermission()) {
      await _showMessage(
        anchor,
        'Mikrofonga ruxsat yo‘q. Tizim sozlamalaridan Ovoz’ga mikrofon ruxsatini bering.',
      );
      return;
    }
    _returnToPanel = mode == DeskMode.panel;
    try {
      await _rec.start((l) {
        level = l;
        notifyListeners();
      });
    } catch (_) {
      await _showMessage(anchor, 'Mikrofonni ochib bo‘lmadi.');
      return;
    }
    phase = OverlayPhase.recording;
    holdMode = hold;
    recStart = DateTime.now();
    level = 0;
    result = null;
    notice = null;
    pasted = false;
    pasteFailed = false;
    await _expandAt(anchor);
    _clock?.cancel();
    _clock = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => notifyListeners(),
    );
    await _registerEsc();
  }

  Future<void> _expandAt(Offset anchor) async {
    final area = await _workAreaFor(anchor);
    final w = activeSize.width;
    final h = activeSize.height;
    const m = 72.0;
    final onRight = anchor.dx > area.center.dx;
    final lower = anchor.dy > area.top + area.height * 0.62;
    var local = Offset(onRight ? w - m : m, lower ? h - m : m);
    var topLeft = anchor - local;
    topLeft = Offset(
      topLeft.dx.clamp(area.left, area.right - w).toDouble(),
      topLeft.dy.clamp(area.top, area.bottom - h).toDouble(),
    );
    local = anchor - topLeft;
    local = Offset(local.dx.clamp(48.0, w - 48), local.dy.clamp(48.0, h - 48));
    cardRight = !onRight;
    cardBelow = !lower;
    if (mode != DeskMode.overlay) await _prepareOverlayWindow();
    bubbleLocal = local;
    expanded = true;
    notifyListeners();
    await windowManager.setBounds(Rect.fromLTWH(topLeft.dx, topLeft.dy, w, h));
    await bridge.showInactive();
  }

  Future<void> stop() async {
    if (_busy || phase != OverlayPhase.recording) return;
    _busy = true;
    try {
      await _stop();
    } finally {
      _busy = false;
    }
  }

  Future<void> _stop() async {
    _clock?.cancel();
    await _unregisterEsc();
    final r = await _rec.stop();
    level = 0;
    if (r == null || r.$2 < 700) {
      if (r != null) _deleteQuietly(r.$1);
      return _flash('Juda qisqa — gapirib bo‘lgach yana bosing.');
    }
    if (_rec.peak < 0.2) {
      _deleteQuietly(r.$1);
      return _flash('Ovoz eshitilmadi. Mikrofonga yaqinroq gapiring.');
    }
    phase = OverlayPhase.loading;
    notifyListeners();

    final s = app.settings.value;
    String? previousClipboard;
    if (!s.autoCopy && s.pasteAtCursor) {
      previousClipboard = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    }
    final e = await app.transcribe(r.$1, r.$2);
    result = e;
    if (!e.isError && e.text.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: e.text));
      if (s.pasteAtCursor && _targetCaptured) {
        pasted = await bridge.paste();
        pasteFailed = !pasted;
        if (pasted && previousClipboard != null) {
          final prev = previousClipboard;
          Future.delayed(
            const Duration(milliseconds: 700),
            () => Clipboard.setData(ClipboardData(text: prev)),
          );
        }
      }
    }
    phase = OverlayPhase.result;
    notifyListeners();
    final showCard = s.showResult || e.isError || pasteFailed;
    if (!showCard) {
      _scheduleCollapse(const Duration(milliseconds: 1300));
    } else if (s.autoHideSec > 0) {
      _scheduleCollapse(
        Duration(seconds: s.autoHideSec + (e.isError || pasteFailed ? 4 : 0)),
      );
    }
  }

  /// Esc while recording: throw the recording away.
  Future<void> cancel() async {
    if (phase != OverlayPhase.recording) return;
    _clock?.cancel();
    await _unregisterEsc();
    final r = await _rec.stop();
    if (r != null) _deleteQuietly(r.$1);
    level = 0;
    await collapse();
  }

  Future<void> retry() async {
    final e = result;
    if (e == null || !e.hasAudio) return;
    _cancelHide();
    phase = OverlayPhase.loading;
    notifyListeners();
    final n = await app.retry(e);
    result = n ?? e;
    phase = OverlayPhase.result;
    notifyListeners();
  }

  Future<void> _showMessage(Offset anchor, String msg) async {
    _returnToPanel = mode == DeskMode.panel;
    await _expandAt(anchor);
    await _flash(msg, const Duration(seconds: 6));
  }

  Future<void> _flash(
    String msg, [
    Duration d = const Duration(milliseconds: 2600),
  ]) async {
    notice = msg;
    result = null;
    phase = OverlayPhase.result;
    notifyListeners();
    _scheduleCollapse(d);
  }

  void keepCardOpen() => _cancelHide();

  void _scheduleCollapse(Duration d) {
    _cancelHide();
    _hideTimer = Timer(d, collapse);
  }

  void _cancelHide() {
    _hideTimer?.cancel();
    _hideTimer = null;
  }

  /// Back to the floating button, the hidden state or the app window — whatever was there before.
  Future<void> collapse() async {
    _cancelHide();
    phase = OverlayPhase.idle;
    result = null;
    notice = null;
    expanded = false;
    notifyListeners();
    if (_returnToPanel) {
      _returnToPanel = false;
      await showPanel(activate: false);
    } else if (app.settings.value.desktopBubble) {
      await enterBubble();
    } else {
      await _hideAll();
    }
  }

  void _deleteQuietly(File f) {
    f.delete().catchError((_) => f);
  }

  // ------------------------------------------------------------------ debug demo (screenshots)

  Timer? _demo;

  /// Debug builds only: fake overlay states for screenshots without a microphone.
  Future<void> debugDemo(String what) async {
    _demo?.cancel();
    final p = await screenRetriever.getCursorScreenPoint();
    final anchor = p + const Offset(28, 28);
    if (what == 'rec') {
      _returnToPanel = mode == DeskMode.panel;
      phase = OverlayPhase.recording;
      recStart = DateTime.now().subtract(const Duration(seconds: 3));
      await _expandAt(anchor);
      var t = 0.0;
      _demo = Timer.periodic(const Duration(milliseconds: 60), (_) {
        t += 0.06;
        level = (0.45 + 0.35 * (t * 7).remainder(2 * 3.14159).abs() / 6.28)
            .clamp(0, 1)
            .toDouble();
        notifyListeners();
      });
    } else if (what == 'load') {
      phase = OverlayPhase.loading;
      notifyListeners();
    } else if (what == 'result') {
      phase = OverlayPhase.result;
      pasted = true;
      result = HistoryEntry(
        id: -1,
        createdAt: DateTime.now(),
        text:
            'Assalomu alaykum! Ertangi uchrashuvni soat 10:00 ga ko‘chirsak bo‘ladimi? Hujjatlarni bugun kechqurun yuboraman.',
        durationMs: 5200,
        model: 'gemini-3.5-flash',
        status: 'ok',
        source: 'desktop',
        latencyMs: 1400,
      );
      if (!expanded) await _expandAt(anchor);
      notifyListeners();
    } else if (what == 'end') {
      level = 0;
      await collapse();
    }
  }

  // ------------------------------------------------------------------ dragging the bubble

  Future<void> dragStart() async {
    if (expanded) return;
    final cursor = await screenRetriever.getCursorScreenPoint();
    final pos = await windowManager.getPosition();
    try {
      _displays = await screenRetriever.getAllDisplays();
    } catch (_) {}
    _dragGrab = cursor - pos;
    dragging = true;
    notifyListeners();
  }

  Future<void> dragUpdate() async {
    final grab = _dragGrab;
    if (grab == null || _dragBusy) return;
    _dragBusy = true;
    try {
      final cursor = await screenRetriever.getCursorScreenPoint();
      await windowManager.setPosition(cursor - grab);
      final area = _displays.isEmpty
          ? const Rect.fromLTWH(0, 0, 1280, 800)
          : _areaAt(cursor);
      final closeSpot = Offset(area.center.dx, area.bottom - 70);
      final over = (cursor - closeSpot).distance < 110;
      if (over != overClose) {
        overClose = over;
        notifyListeners();
      }
    } finally {
      _dragBusy = false;
    }
  }

  Rect _areaAt(Offset p) {
    for (final d in _displays) {
      final r = _area(d);
      if (r.inflate(1).contains(p)) return r;
    }
    return _area(_displays.first);
  }

  Future<void> dragEnd() async {
    if (_dragGrab == null) return;
    _dragGrab = null;
    dragging = false;
    if (overClose) {
      overClose = false;
      notifyListeners();
      // Dropped on the bottom centre: hide the button. Ovoz keeps listening for the shortcut.
      await app.settings.update((s) => s.copyWith(desktopBubble: false));
      await _hideAll();
      return;
    }
    notifyListeners();
    final pos = await windowManager.getPosition();
    final centre = pos + const Offset(bubbleWindow / 2, bubbleWindow / 2);
    final area = _displays.isEmpty
        ? await _workAreaFor(centre)
        : _areaAt(centre);
    final x = centre.dx < area.center.dx
        ? area.left + 6
        : area.right - bubbleWindow - 6;
    final y = pos.dy
        .clamp(area.top + 6, area.bottom - bubbleWindow - 6)
        .toDouble();
    final snapped = Offset(x, y);
    _bubblePos = snapped;
    await windowManager.setPosition(snapped, animate: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _bubblePrefKey,
      jsonEncode({'x': snapped.dx, 'y': snapped.dy}),
    );
  }
}

/// "⌃⇧Space" on macOS, "Ctrl+Alt+Space" elsewhere.
String hotkeyLabel(HotKey h) {
  final mac = Platform.isMacOS;
  final mods = (h.modifiers ?? const <HotKeyModifier>[]).map((m) {
    switch (m) {
      case HotKeyModifier.control:
        return mac ? '⌃' : 'Ctrl';
      case HotKeyModifier.shift:
        return mac ? '⇧' : 'Shift';
      case HotKeyModifier.alt:
        return mac ? '⌥' : 'Alt';
      case HotKeyModifier.meta:
        return mac ? '⌘' : (Platform.isWindows ? 'Win' : 'Super');
      case HotKeyModifier.capsLock:
        return 'Caps';
      case HotKeyModifier.fn:
        return 'Fn';
    }
  }).toList();
  String key;
  try {
    final label = h.logicalKey.keyLabel;
    key = label.trim().isEmpty
        ? 'Space'
        : (label.length == 1 ? label.toUpperCase() : label);
  } catch (_) {
    key = '?';
  }
  if (key == ' ') key = 'Space';
  return mac ? '${mods.join()}$key' : [...mods, key].join('+');
}
