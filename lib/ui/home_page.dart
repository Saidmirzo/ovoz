import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/app_state.dart';
import '../core/history.dart';
import '../core/native_bridge.dart';
import '../core/platform.dart';
import '../desktop/desktop_bridge.dart';
import '../desktop/desktop_controller.dart';
import '../desktop/hotkey_dialog.dart';
import '../core/recorder.dart';
import 'mic_button.dart';
import 'theme.dart';
import 'tour.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _rec = VoiceRecorder();
  final app = AppState.instance;
  MicState _state = MicState.idle;
  double _level = 0;
  bool _tapMode = false;
  bool _starting = false;
  DateTime? _recStart;
  Timer? _clock;
  HistoryEntry? _last;
  bool _copied = false;
  StreamSubscription<void>? _shortcut;

  @override
  void initState() {
    super.initState();
    // Desktop: the global shortcut pressed while this window is focused records right here.
    if (isDesktop) {
      _shortcut = DesktopController.instance.inAppToggle.listen((_) {
        if (_state == MicState.recording) {
          _stop();
        } else if (_state == MicState.idle) {
          _start(tap: true);
        }
      });
    }
  }

  @override
  void dispose() {
    _shortcut?.cancel();
    _clock?.cancel();
    _rec.dispose();
    super.dispose();
  }

  Future<void> _start({required bool tap}) async {
    if (_state != MicState.idle || _starting) return;
    _starting = true;
    try {
      await _startRecording(tap: tap);
    } finally {
      _starting = false;
    }
  }

  Future<void> _startRecording({required bool tap}) async {
    if (!await _rec.hasPermission()) {
      _snack('Mikrofon ruxsati kerak');
      return;
    }
    HapticFeedback.mediumImpact();
    try {
      await _rec.start((l) {
        if (mounted) setState(() => _level = l);
      });
    } catch (e) {
      _snack('Mikrofonni ochib bo‘lmadi');
      return;
    }
    setState(() {
      _state = MicState.recording;
      _tapMode = tap;
      _recStart = DateTime.now();
    });
    _clock = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _stop() async {
    if (_state != MicState.recording) return;
    _clock?.cancel();
    final r = await _rec.stop();
    setState(() {
      _level = 0;
    });
    if (r == null || r.$2 < 700) {
      if (r != null) {
        try {
          await r.$1.delete();
        } catch (_) {}
      }
      setState(() => _state = MicState.idle);
      _snack('Juda qisqa — bosib turib gapiring');
      return;
    }
    if (_rec.peak < 0.2) {
      try {
        await r.$1.delete();
      } catch (_) {}
      setState(() => _state = MicState.idle);
      _snack('Ovoz eshitilmadi — mikrofonga yaqinroq gapiring');
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _state = MicState.loading);
    final e = await app.transcribe(r.$1, r.$2);
    if (!mounted) return;
    setState(() {
      _state = MicState.idle;
      _last = e;
      _copied = !e.isError && app.settings.value.autoCopy;
    });
  }

  Future<void> _retry() async {
    final e = _last;
    if (e == null) return;
    setState(() => _state = MicState.loading);
    final n = await app.retry(e);
    if (!mounted) return;
    setState(() {
      _state = MicState.idle;
      _last = n ?? e;
      _copied = n != null && !n.isError && app.settings.value.autoCopy;
    });
  }

  void _snack(String m) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  String get _status {
    switch (_state) {
      case MicState.recording:
        final s = DateTime.now()
            .difference(_recStart ?? DateTime.now())
            .inSeconds;
        return 'Tinglayapman  ${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
      case MicState.loading:
        return 'Matnga aylantirilmoqda…';
      case MicState.idle:
        return 'Bosib turing va gapiring';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Row(
              children: [
                const LogoMark(size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Ovoz',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      Text(
                        'O‘zbekcha ovozdan matnga',
                        style: TextStyle(
                          color: cs.onSurface.withValues(alpha: 0.55),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (NativeBridge.instance.supportsBubble)
              KeyedSubtree(key: TourKeys.bubble, child: const _BubbleCard()),
            if (isDesktop) const _DesktopCard(),
            const SizedBox(height: 8),
            Center(
              key: TourKeys.mic,
              child: MicButton(
                state: _state,
                level: _level,
                onHoldStart: () => _start(tap: false),
                onHoldEnd: () {
                  if (!_tapMode) _stop();
                },
                onTap: () {
                  if (_state == MicState.recording && _tapMode) {
                    _stop();
                  } else if (_state == MicState.idle) {
                    _start(tap: true);
                  }
                },
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                _status,
                key: ValueKey(_state),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _state == MicState.recording
                      ? Brand.rose
                      : cs.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _state == MicState.recording && _tapMode
                  ? 'Tugatish uchun yana bosing'
                  : 'yoki bir marta bosing — qayta bosguncha yozadi',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: cs.onSurface.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 22),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              child: _last == null
                  ? const _HowTo()
                  : _ResultCard(
                      entry: _last!,
                      copied: _copied,
                      onCopied: () => setState(() => _copied = true),
                      onRetry: _retry,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Desktop: how to dictate anywhere + floating button switch + permission hints.
class _DesktopCard extends StatelessWidget {
  const _DesktopCard();

  @override
  Widget build(BuildContext context) {
    final c = DesktopController.instance;
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([c, AppState.instance.settings]),
      builder: (context, _) {
        final hk = hotkeyLabel(c.hotKey);
        final s = AppState.instance.settings.value;
        return Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        gradient: Brand.gradient,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        hk,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Istalgan dasturda yozing',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => showHotkeyDialog(context),
                      child: const Text('O‘zgartirish'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Kursorni matn joyiga qo‘ying → $hk → gapiring → yana $hk. '
                  'Matn o‘sha joyga yoziladi va buferda ham qoladi. Esc — bekor qilish.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: cs.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                if (c.hotkeyError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    c.hotkeyError!,
                    style: TextStyle(color: cs.error, fontSize: 12.5),
                  ),
                ],
                if (!c.trusted) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                    decoration: BoxDecoration(
                      color: Brand.coral.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.keyboard_alt_rounded,
                          color: Brand.coral,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Kursor joyiga avtomatik yozish uchun Accessibility ruxsatini bering.',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            await DesktopBridge.instance.isTrusted(
                              prompt: true,
                            );
                            await DesktopBridge.instance
                                .openAccessibilitySettings();
                          },
                          child: const Text('Ruxsat berish'),
                        ),
                      ],
                    ),
                  ),
                ],
                if (c.wayland) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Wayland: matn buferga tushadi, Ctrl+V bilan joylang.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: cs.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
                const Divider(height: 22),
                Row(
                  children: [
                    Icon(Icons.bubble_chart_rounded, color: cs.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Suzuvchi tugma',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Doim ekranda turadi. O‘chiq bo‘lsa — faqat yorliq bosilganda chiqadi',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: s.desktopBubble,
                      onChanged: (v) => AppState.instance.settings.update(
                        (x) => x.copyWith(desktopBubble: v),
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: c.hidePanel,
                    icon: const Icon(Icons.south_east_rounded, size: 18),
                    label: Text(
                      s.desktopBubble
                          ? 'Oynani yopib, tugmaga o‘tish'
                          : 'Oynani yopish (fonda ishlaydi)',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BubbleCard extends StatelessWidget {
  const _BubbleCard();

  Future<void> _toggle(BuildContext context, bool on) async {
    final app = AppState.instance;
    final b = NativeBridge.instance;
    if (!on) {
      await b.stopBubble();
      await Future.delayed(const Duration(milliseconds: 400));
      await app.refreshBubble();
      return;
    }
    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Mikrofon ruxsatisiz ishlamaydi'),
            action: SnackBarAction(
              label: 'Sozlamalar',
              onPressed: openAppSettings,
            ),
          ),
        );
      }
      return;
    }
    await Permission.notification.request();
    if (!await b.canDrawOverlays()) {
      if (!context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.layers_rounded, size: 32),
          title: const Text('Ekran ustida ko‘rsatish'),
          content: const Text(
            'Suzuvchi tugma boshqa ilovalar ustida turishi uchun ruxsat kerak. Ochilgan sahifada “Ovoz” ni toping va ruxsatni yoqing.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keyinroq'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Ruxsat berish'),
            ),
          ],
        ),
      );
      if (ok == true) {
        app.pendingBubbleStart = true;
        await b.requestOverlay();
      }
      return;
    }
    await b.startBubble();
    await Future.delayed(const Duration(milliseconds: 500));
    await app.refreshBubble();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.instance,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final app = AppState.instance;
    final on = app.bubbleRunning;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
      decoration: BoxDecoration(
        gradient: on ? Brand.gradient : null,
        color: on ? null : Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(24),
        border: on
            ? null
            : Border.all(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
              ),
        boxShadow: on
            ? [
                BoxShadow(
                  color: Brand.indigo.withValues(alpha: 0.3),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: on
                      ? Colors.white.withValues(alpha: 0.2)
                      : Brand.indigo.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.bubble_chart_rounded,
                  color: on ? Colors.white : Brand.indigo,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Suzuvchi tugma',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: on ? Colors.white : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      on
                          ? 'Faol · istalgan ilovada ishlaydi'
                          : app.overlayGranted
                          ? 'O‘chiq · yoqing va ilovadan chiqing'
                          : 'Ekran ustida ko‘rsatish ruxsati kerak',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: on
                            ? Colors.white70
                            : Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: on,
                onChanged: (v) => _toggle(context, v),
                activeTrackColor: Colors.white.withValues(alpha: 0.35),
              ),
            ],
          ),
          if (on) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const SizedBox(width: 4),
                const Expanded(
                  child: Text(
                    'Chekkadagi tugmani bosib turing — gapiring — qo‘yib yuboring. Matn nusxalanadi.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Brand.indigo,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => NativeBridge.instance.moveToBackground(),
                  child: const Text('Sinab ko‘rish'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HowTo extends StatelessWidget {
  const _HowTo();
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget step(IconData i, String t, String s) => Expanded(
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(i, color: cs.primary, size: 22),
          ),
          const SizedBox(height: 8),
          Text(
            t,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Text(
            s,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: cs.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            step(
              Icons.touch_app_rounded,
              'Bosib turing',
              'Tugmani ushlab turing',
            ),
            step(
              Icons.record_voice_over_rounded,
              'Gapiring',
              'Tabiiy, odatdagidek',
            ),
            step(Icons.content_paste_rounded, 'Joylang', 'Matn buferda tayyor'),
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.entry,
    required this.copied,
    required this.onCopied,
    required this.onRetry,
  });
  final HistoryEntry entry;
  final bool copied;
  final VoidCallback onCopied;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final err = entry.isError;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: err ? Colors.redAccent : Brand.mint,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  err ? 'Xatolik' : 'Matn tayyor',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text(
                  '${(entry.latencyMs / 1000).toStringAsFixed(1)} s',
                  style: TextStyle(
                    fontSize: 12,
                    color: cs.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SelectableText(
              err ? (entry.error ?? 'Xatolik') : entry.text,
              style: TextStyle(
                fontSize: 17,
                height: 1.45,
                color: err ? Colors.redAccent : null,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (err && File(entry.audioPath ?? '').existsSync())
                  FilledButton.tonalIcon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Qayta urinish'),
                  ),
                if (!err)
                  FilledButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: entry.text));
                      HapticFeedback.selectionClick();
                      onCopied();
                    },
                    icon: Icon(
                      copied ? Icons.check_rounded : Icons.copy_rounded,
                      size: 18,
                    ),
                    label: Text(copied ? 'Nusxalandi' : 'Nusxalash'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
