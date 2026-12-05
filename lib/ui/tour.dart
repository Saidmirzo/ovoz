import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/native_bridge.dart';
import 'theme.dart';

/// Widgets the first-run guide points at.
class TourKeys {
  static final bubble = GlobalKey(debugLabel: 'tour-bubble');
  static final mic = GlobalKey(debugLabel: 'tour-mic');
  static final navBar = GlobalKey(debugLabel: 'tour-nav');
}

class _Step {
  const _Step(this.icon, this.title, this.text, {this.target, this.navIndex});
  final IconData icon;
  final String title;
  final String text;
  final GlobalKey? target;

  /// When set, highlights one of the 3 bottom-navigation items.
  final int? navIndex;
}

/// Short spotlight guide shown on first launch (and from Settings → “Qo‘llanma”).
class Tour {
  static const _pref = 'ovoz_tour_done';

  /// Set by the app shell: switches to the home tab and replays the guide.
  static VoidCallback? replay;

  static Future<void> showIfFirstRun(BuildContext context) async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_pref) ?? false) return;
    if (!context.mounted) return;
    await show(context);
  }

  static Future<void> show(BuildContext context) async {
    final steps = <_Step>[
      if (NativeBridge.instance.supportsBubble)
        _Step(
          Icons.bubble_chart_rounded,
          '1. Shu yerdan boshlang',
          'Suzuvchi tugmani yoqing. Mikrofon va “boshqa ilovalar ustida ko‘rsatish” ruxsatini bering — tugma ekran chekkasida istalgan ilova ustida turadi.',
          target: TourKeys.bubble,
        ),
      _Step(
        Icons.mic_rounded,
        NativeBridge.instance.supportsBubble
            ? '2. Bosib turing va gapiring'
            : '1. Bosib turing va gapiring',
        'Tugmani bosib turing, gapiring va qo‘yib yuboring. Bir marta bossangiz — qayta bosguncha yozadi. Matn avtomatik nusxalanadi.',
        target: TourKeys.mic,
      ),
      const _Step(
        Icons.history_rounded,
        'Tarix',
        'Barcha yozuvlar shu yerda saqlanadi: qidirish, nusxalash, qayta aylantirish.',
        navIndex: 1,
      ),
      const _Step(
        Icons.tune_rounded,
        'Sozlamalar',
        'API kalitlar, model, natija oynasi, avto-nusxalash, Lotin/Kirill — hammasi shu yerda.',
        navIndex: 2,
      ),
    ];
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: false,
        transitionDuration: const Duration(milliseconds: 250),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, a, _) => FadeTransition(
          opacity: a,
          child: _TourView(steps: steps),
        ),
      ),
    );
    final p = await SharedPreferences.getInstance();
    await p.setBool(_pref, true);
  }
}

class _TourView extends StatefulWidget {
  const _TourView({required this.steps});
  final List<_Step> steps;
  @override
  State<_TourView> createState() => _TourViewState();
}

class _TourViewState extends State<_TourView>
    with SingleTickerProviderStateMixin {
  int _i = 0;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Rect? _targetRect(_Step s) {
    final key = s.navIndex != null ? TourKeys.navBar : s.target;
    final box = key?.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final r = box.localToGlobal(Offset.zero) & box.size;
    if (s.navIndex == null) return r.inflate(8);
    final w = r.width / 3;
    return Rect.fromLTWH(
      r.left + w * s.navIndex!,
      r.top,
      w,
      r.height,
    ).deflate(4);
  }

  void _next() {
    if (_i < widget.steps.length - 1) {
      setState(() => _i++);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.steps[_i];
    final hole = _targetRect(s);
    final size = MediaQuery.sizeOf(context);
    final last = _i == widget.steps.length - 1;
    final cs = Theme.of(context).colorScheme;

    final card = Material(
      color: Theme.of(context).cardTheme.color,
      borderRadius: BorderRadius.circular(24),
      elevation: 12,
      shadowColor: Colors.black45,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    gradient: Brand.gradient,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(s.icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              s.text,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: cs.onSurface.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (var k = 0; k < widget.steps.length; k++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 5),
                    width: k == _i ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: k == _i
                          ? Brand.indigo
                          : cs.onSurface.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                const Spacer(),
                if (!last)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('O‘tkazib yuborish'),
                  ),
                const SizedBox(width: 4),
                FilledButton(
                  onPressed: _next,
                  child: Text(last ? 'Boshlash' : 'Keyingi'),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    // Card goes below the target if there is room, otherwise above; centred without a target.
    Widget placed;
    if (hole == null) {
      placed = Center(
        child: Padding(padding: const EdgeInsets.all(20), child: card),
      );
    } else {
      final below = hole.center.dy < size.height * 0.5;
      placed = Positioned(
        left: 16,
        right: 16,
        top: below ? hole.bottom + 18 : null,
        bottom: below ? null : size.height - hole.top + 18,
        child: card,
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (_, _) =>
                    CustomPaint(painter: _SpotPainter(hole, _pulse.value)),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: KeyedSubtree(
              key: ValueKey(_i),
              child: Stack(children: [placed]),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotPainter extends CustomPainter {
  _SpotPainter(this.hole, this.t);
  final Rect? hole;
  final double t;

  @override
  void paint(Canvas c, Size size) {
    final scrim = Paint()..color = const Color(0xC0101020);
    final full = Path()..addRect(Offset.zero & size);
    if (hole == null) {
      c.drawPath(full, scrim);
      return;
    }
    final radius = Radius.circular(
      hole!.shortestSide > 120 ? 26 : hole!.shortestSide / 2,
    );
    final rr = RRect.fromRectAndRadius(hole!, radius);
    c.drawPath(
      Path.combine(PathOperation.difference, full, Path()..addRRect(rr)),
      scrim,
    );
    // pulsing ring
    final grow = 4 + t * 14;
    c.drawRRect(
      RRect.fromRectAndRadius(
        hole!.inflate(grow),
        radius + Radius.circular(grow),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Brand.violet.withValues(alpha: (1 - t) * 0.9),
    );
    c.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_SpotPainter o) => o.hole != hole || o.t != t;
}
