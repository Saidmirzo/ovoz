import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'theme.dart';

enum MicState { idle, recording, loading }

/// Big hold-to-talk button with a voice-reactive aura (same language as the floating bubble).
class MicButton extends StatefulWidget {
  const MicButton({
    super.key,
    required this.state,
    required this.level,
    required this.onHoldStart,
    required this.onHoldEnd,
    required this.onTap,
    this.size = 112,
  });

  final MicState state;
  final double level;
  final VoidCallback onHoldStart;
  final VoidCallback onHoldEnd;
  final VoidCallback onTap;
  final double size;

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();
  double _smooth = 0;
  bool _pressed = false;
  final _start = DateTime.now();

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final area = widget.size * 2.6;
    return RawGestureDetector(
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: const Duration(milliseconds: 260),
              ),
              (r) => r
                ..onLongPressStart = (_) {
                  widget.onHoldStart();
                }
                ..onLongPressEnd = (_) {
                  setState(() => _pressed = false);
                  widget.onHoldEnd();
                },
            ),
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              () => TapGestureRecognizer(),
              (r) => r
                ..onTapDown = (_) {
                  setState(() => _pressed = true);
                }
                ..onTapCancel = () {
                  setState(() => _pressed = false);
                }
                ..onTapUp = (_) {
                  setState(() => _pressed = false);
                }
                ..onTap = widget.onTap,
            ),
      },
      child: AnimatedBuilder(
        animation: _ticker,
        builder: (context, _) {
          _smooth += (widget.level - _smooth) * 0.3;
          final t = DateTime.now().difference(_start).inMilliseconds / 1000.0;
          return SizedBox(
            width: area,
            height: area,
            child: CustomPaint(
              painter: _AuraPainter(
                t: t,
                level: _smooth,
                radius: widget.size / 2,
                state: widget.state,
                dark: Theme.of(context).brightness == Brightness.dark,
              ),
              child: Center(
                child: AnimatedScale(
                  scale: _pressed
                      ? 0.92
                      : (widget.state == MicState.recording
                            ? 1 + _smooth * 0.08
                            : 1),
                  duration: const Duration(milliseconds: 120),
                  child: _Core(
                    size: widget.size,
                    state: widget.state,
                    t: t,
                    level: _smooth,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Core extends StatelessWidget {
  const _Core({
    required this.size,
    required this.state,
    required this.t,
    required this.level,
  });
  final double size;
  final MicState state;
  final double t;
  final double level;

  @override
  Widget build(BuildContext context) {
    final rec = state == MicState.recording;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: rec ? Brand.recGradient : Brand.gradient,
        boxShadow: [
          BoxShadow(
            color: (rec ? Brand.rose : Brand.indigo).withValues(alpha: 0.45),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: switch (state) {
        MicState.idle => Icon(
          Icons.mic_rounded,
          color: Colors.white,
          size: size * 0.44,
        ),
        MicState.recording => CustomPaint(painter: _BarsPainter(t, level)),
        MicState.loading => Padding(
          padding: EdgeInsets.all(size * 0.26),
          child: const CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 3.5,
            strokeCap: StrokeCap.round,
          ),
        ),
      },
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.t, this.level);
  final double t;
  final double level;

  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2;
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = r * 0.12
      ..strokeCap = StrokeCap.round;
    const shape = [0.45, 0.75, 1.0, 0.75, 0.45];
    for (var i = 0; i < 5; i++) {
      final x = r + (i - 2) * r * 0.22;
      final wave = math.sin(t * 7.5 + i * 1.3) * 0.5 + 0.5;
      final h =
          r * (0.12 + shape[i] * (0.16 + level * 0.5) * (0.55 + 0.45 * wave));
      c.drawLine(Offset(x, r - h), Offset(x, r + h), p);
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => true;
}

class _AuraPainter extends CustomPainter {
  _AuraPainter({
    required this.t,
    required this.level,
    required this.radius,
    required this.state,
    required this.dark,
  });
  final double t;
  final double level;
  final double radius;
  final MicState state;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r0 = radius;
    if (state == MicState.idle) {
      // calm breathing halo
      final b = 0.5 + 0.5 * math.sin(t * 2);
      final halo = Paint()
        ..color = Brand.indigo.withValues(alpha: 0.10 + 0.05 * b);
      canvas.drawCircle(c, r0 * (1.28 + 0.06 * b), halo);
      canvas.drawCircle(
        c,
        r0 * (1.58 + 0.08 * b),
        Paint()..color = Brand.indigo.withValues(alpha: 0.05),
      );
      return;
    }
    if (state == MicState.loading) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          colors: [Brand.indigo.withValues(alpha: 0), Brand.violet],
          transform: GradientRotation(t * 4),
        ).createShader(Rect.fromCircle(center: c, radius: r0 * 1.35));
      canvas.drawCircle(c, r0 * 1.35, p);
      return;
    }
    // recording: glow
    final glowR = r0 * (2.0 + level * 0.9);
    canvas.drawCircle(
      c,
      glowR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Brand.rose.withValues(alpha: 0.35),
            Brand.violet.withValues(alpha: 0.12),
            Brand.violet.withValues(alpha: 0),
          ],
          stops: [r0 / glowR, 0.7, 1],
        ).createShader(Rect.fromCircle(center: c, radius: glowR)),
    );
    // ripples
    for (var i = 0; i < 3; i++) {
      final ph = ((t / 1.6) + i / 3) % 1;
      canvas.drawCircle(
        c,
        r0 + ph * r0 * (1.1 + level * 0.6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Brand.rose.withValues(alpha: (1 - ph) * 0.45),
      );
    }
    // organic blob
    final path = Path();
    const steps = 96;
    for (var s = 0; s <= steps; s++) {
      final th = s / steps * 2 * math.pi;
      final wob =
          math.sin(5 * th + t * 3.1) * 0.55 + math.sin(3 * th - t * 2.3) * 0.45;
      final rr = r0 + 8 + (4 + level * 22) * (0.5 + 0.5 * wob);
      final pt = c + Offset(math.cos(th), math.sin(th)) * rr;
      s == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * 1.05);
    canvas.translate(-c.dx, -c.dy);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..shader = const SweepGradient(
          colors: [Brand.rose, Color(0xFFFFB86B), Brand.violet, Brand.rose],
        ).createShader(Rect.fromCircle(center: c, radius: r0 * 2)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AuraPainter old) => true;
}
