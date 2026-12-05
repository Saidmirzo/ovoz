import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/mic_button.dart';
import '../ui/theme.dart';
import 'desktop_controller.dart';

/// Everything the transparent overlay window shows: the floating button, the recording
/// animation next to the text cursor and the small result card.
class OverlayView extends StatelessWidget {
  const OverlayView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = DesktopController.instance;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Material(
        type: MaterialType.transparency,
        child: c.expanded ? _Active(c: c) : _IdleBubble(c: c),
      ),
    );
  }
}

class _IdleBubble extends StatefulWidget {
  const _IdleBubble({required this.c});
  final DesktopController c;
  @override
  State<_IdleBubble> createState() => _IdleBubbleState();
}

class _IdleBubbleState extends State<_IdleBubble> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final close = c.overClose;
    final size = c.app.settings.value.bubbleSize.toDouble().clamp(42.0, 64.0);
    final opacity = _hover || c.dragging
        ? 1.0
        : c.app.settings.value.idleOpacity;
    return Center(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Tooltip(
          message:
              'Bosing — yozish · Sudrang — joyini o‘zgartirish · O‘ng tugma — ilovani ochish',
          waitDuration: const Duration(milliseconds: 900),
          child: RawGestureDetector(
            gestures: {
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    TapGestureRecognizer.new,
                    (r) => r
                      ..onTap = () {
                        c.toggle(fromBubble: true);
                      }
                      ..onSecondaryTap = () {
                        c.showPanel();
                      },
                  ),
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    LongPressGestureRecognizer
                  >(
                    () => LongPressGestureRecognizer(
                      duration: const Duration(milliseconds: 380),
                    ),
                    (r) => r
                      ..onLongPressStart = (_) {
                        c.start(fromBubble: true, hold: true);
                      }
                      ..onLongPressEnd = (_) {
                        if (c.holdMode) c.stop();
                      },
                  ),
              PanGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                    PanGestureRecognizer.new,
                    (r) => r
                      ..onStart = (_) {
                        c.dragStart();
                      }
                      ..onUpdate = (_) {
                        c.dragUpdate();
                      }
                      ..onEnd = (_) {
                        c.dragEnd();
                      }
                      ..onCancel = () {
                        c.dragEnd();
                      },
                  ),
            },
            child: AnimatedScale(
              scale: c.dragging ? 1.08 : (_hover ? 1.05 : 1),
              duration: const Duration(milliseconds: 160),
              child: AnimatedOpacity(
                opacity: opacity,
                duration: const Duration(milliseconds: 200),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: close
                        ? const LinearGradient(
                            colors: [Brand.rose, Brand.coral],
                          )
                        : Brand.gradient,
                    boxShadow: [
                      BoxShadow(
                        color: (close ? Brand.rose : Brand.indigo).withValues(
                          alpha: 0.45,
                        ),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                      width: 1.2,
                    ),
                  ),
                  child: Icon(
                    close ? Icons.close_rounded : Icons.mic_rounded,
                    color: Colors.white,
                    size: size * 0.48,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Active extends StatelessWidget {
  const _Active({required this.c});
  final DesktopController c;

  @override
  Widget build(BuildContext context) {
    const micSize = 50.0;
    const area = micSize * 2.6;
    final b = c.bubbleLocal;
    final state = switch (c.phase) {
      OverlayPhase.recording => MicState.recording,
      OverlayPhase.loading => MicState.loading,
      _ => MicState.idle,
    };
    final showCard =
        c.phase == OverlayPhase.result &&
        (c.notice != null ||
            c.result == null ||
            c.app.settings.value.showResult ||
            c.result!.isError ||
            c.pasteFailed);
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final children = <Widget>[];

        // Animated mic (same visual language as the phone app).
        children.add(
          Positioned(
            left: b.dx - area / 2,
            top: b.dy - area / 2,
            width: area,
            height: area,
            child:
                c.phase == OverlayPhase.result &&
                    c.result != null &&
                    !c.result!.isError
                ? _Done(pasted: c.pasted)
                : MicButton(
                    state: state,
                    level: c.level,
                    size: micSize,
                    onHoldStart: () {},
                    onHoldEnd: () {
                      if (c.holdMode) c.stop();
                    },
                    onTap: () => c.toggle(fromBubble: true),
                  ),
          ),
        );

        // Timer / status pill beside the button.
        if (c.phase == OverlayPhase.recording ||
            c.phase == OverlayPhase.loading) {
          const pillW = 190.0;
          final left = c.cardRight
              ? b.dx + micSize * 0.9
              : b.dx - micSize * 0.9 - pillW;
          children.add(
            Positioned(
              left: left.clamp(4.0, w - pillW - 4),
              top: (b.dy - 26).clamp(4.0, h - 56),
              width: pillW,
              child: _Pill(c: c),
            ),
          );
        }

        if (showCard) {
          const cardW = 340.0;
          final left = (c.cardRight ? b.dx - 34 : b.dx + 34 - cardW).clamp(
            6.0,
            w - cardW - 6,
          );
          children.add(
            Positioned(
              left: left,
              width: cardW,
              top: c.cardBelow ? b.dy + 40 : null,
              bottom: c.cardBelow ? null : h - b.dy + 40,
              child: _ResultCard(c: c),
            ),
          );
        }
        return Stack(clipBehavior: Clip.none, children: children);
      },
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.pasted});
  final bool pasted;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.6, end: 1),
        duration: const Duration(milliseconds: 380),
        curve: Curves.elasticOut,
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Brand.mint, Color(0xFF38D9A9)],
            ),
            boxShadow: [
              BoxShadow(
                color: Brand.mint.withValues(alpha: 0.45),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 28),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.c});
  final DesktopController c;

  @override
  Widget build(BuildContext context) {
    final rec = c.phase == OverlayPhase.recording;
    final secs = DateTime.now()
        .difference(c.recStart ?? DateTime.now())
        .inSeconds;
    final time = '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
    final hint = rec
        ? (c.holdMode
              ? 'Qo‘yib yuboring'
              : '${hotkeyLabel(c.hotKey)} — tugatish · Esc — bekor')
        : 'Matnga aylantirilmoqda…';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xE61B1B2F),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: rec ? Brand.rose : Brand.violet,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                rec ? time : 'Bir soniya…',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatefulWidget {
  const _ResultCard({required this.c});
  final DesktopController c;
  @override
  State<_ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<_ResultCard> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final e = c.result;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? Colors.white : const Color(0xFF17172A);
    final isError = e == null || e.isError;
    final title = c.notice != null
        ? 'Diqqat'
        : isError
        ? 'Xatolik'
        : c.pasted
        ? 'Joylandi'
        : 'Matn tayyor';
    final subtitle = c.notice != null
        ? null
        : isError
        ? null
        : c.pasted
        ? 'Kursor turgan joyga yozildi · buferda ham bor'
        : c.pasteFailed
        ? 'Buferga nusxalandi — ${_pasteKeys()} bosing'
        : 'Buferga nusxalandi';
    final body =
        c.notice ?? (isError ? (e?.error ?? 'Noma’lum xatolik') : e.text);
    final dot = c.notice != null
        ? Brand.coral
        : (isError ? Brand.rose : Brand.mint);

    return MouseRegion(
      onEnter: (_) => c.keepCardOpen(),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, (1 - v) * (c.cardBelow ? -8 : 8)),
            child: child,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF1E1E30) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: fg.withValues(alpha: 0.08)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 22,
                offset: Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: dot,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: fg,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: fg.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                  ] else
                    const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: c.collapse,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: fg.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 118),
                child: SingleChildScrollView(
                  child: SelectableText(
                    body,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: isError || c.notice != null
                          ? (c.notice != null ? fg : Brand.rose)
                          : fg,
                    ),
                  ),
                ),
              ),
              if (c.notice == null) ...[
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (isError && e != null && e.hasAudio)
                      _PillButton(
                        label: 'Qayta urinish',
                        icon: Icons.refresh_rounded,
                        onTap: c.retry,
                      )
                    else
                      _PillButton(
                        label: 'Ilovada ochish',
                        icon: Icons.open_in_new_rounded,
                        onTap: () async {
                          await c.collapse();
                          await c.showPanel();
                        },
                      ),
                    const SizedBox(width: 8),
                    if (!isError)
                      _PillButton(
                        label: _copied ? 'Nusxalandi' : 'Nusxalash',
                        icon: _copied
                            ? Icons.check_rounded
                            : Icons.copy_rounded,
                        primary: true,
                        onTap: () async {
                          await Clipboard.setData(ClipboardData(text: e.text));
                          setState(() => _copied = true);
                        },
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _pasteKeys() =>
      Theme.of(context).platform == TargetPlatform.macOS ? '⌘V' : 'Ctrl+V';
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            gradient: primary ? Brand.gradient : null,
            color: primary
                ? null
                : (dark ? Colors.white10 : const Color(0xFFEFEFFB)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: primary ? Colors.white : Brand.indigo,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: primary ? Colors.white : Brand.indigo,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
