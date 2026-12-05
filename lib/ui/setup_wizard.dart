import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_state.dart';
import '../core/gemini.dart';
import '../core/platform.dart';
import '../core/recorder.dart';
import '../desktop/desktop_bridge.dart';
import '../desktop/desktop_controller.dart';
import '../desktop/hotkey_dialog.dart';
import 'theme.dart';

const kApiKeyUrl = 'https://aistudio.google.com/apikey';

/// Short first-run guide: welcome → Gemini API key → (desktop) permissions → (desktop) shortcut.
class SetupWizard extends StatefulWidget {
  const SetupWizard({super.key});

  static const _pref = 'ovoz_setup_done';

  /// Debug screenshots: open on a given page.
  static int debugStartPage = 0;

  /// Shows the wizard once. Returns true if it was shown.
  static Future<bool> showIfFirstRun(BuildContext context) async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_pref) ?? false) return false;
    if (!context.mounted) return false;
    await show(context);
    return true;
  }

  static Future<bool> show(BuildContext context) async {
    if (isDesktop) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Dialog(
          insetPadding: EdgeInsets.all(24),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(24)),
          ),
          child: SizedBox(width: 560, height: 600, child: SetupWizard()),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => const SetupWizard(),
        ),
      );
    }
    final p = await SharedPreferences.getInstance();
    await p.setBool(_pref, true);
    return true;
  }

  @override
  State<SetupWizard> createState() => _SetupWizardState();
}

class _SetupWizardState extends State<SetupWizard> {
  late final _page = PageController(initialPage: SetupWizard.debugStartPage);
  late int _i = SetupWizard.debugStartPage;

  late final List<Widget> _pages = [
    const _Welcome(),
    const _ApiKeyStep(),
    if (isDesktop) const _PermissionsStep(),
    if (isDesktop) const _ShortcutStep(),
  ];

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _go(int i) {
    setState(() => _i = i);
    _page.animateToPage(
      i,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final last = _i == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
              child: Row(
                children: [
                  for (var k = 0; k < _pages.length; k++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.only(right: 6),
                      width: k == _i ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: k <= _i
                            ? Brand.indigo
                            : cs.onSurface.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  const Spacer(),
                  if (!last)
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('O‘tkazib yuborish'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _page,
                physics: const NeverScrollableScrollPhysics(),
                children: _pages,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              child: Row(
                children: [
                  if (_i > 0)
                    OutlinedButton.icon(
                      onPressed: () => _go(_i - 1),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('Orqaga'),
                    ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: last
                        ? () => Navigator.of(context).pop()
                        : () => _go(_i + 1),
                    icon: Icon(
                      last ? Icons.check_rounded : Icons.arrow_forward_rounded,
                      size: 18,
                    ),
                    label: Text(last ? 'Boshlash' : 'Keyingi'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepScaffold extends StatelessWidget {
  const _StepScaffold({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: Brand.gradient,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: Colors.white, size: 28),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 14.5,
            height: 1.4,
            color: cs.onSurface.withValues(alpha: 0.65),
          ),
        ),
        const SizedBox(height: 20),
        ...children,
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: cs.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.35,
                    color: cs.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();
  @override
  Widget build(BuildContext context) {
    final hk = isDesktop
        ? hotkeyLabel(DesktopController.instance.hotKey)
        : null;
    return _StepScaffold(
      icon: Icons.graphic_eq_rounded,
      title: 'Ovoz’ga xush kelibsiz!',
      subtitle:
          'Gapiring — Ovoz o‘zbekcha nutqni aniq matnga aylantiradi. Sozlash 1 daqiqa oladi.',
      children: [
        _Bullet(
          icon: Icons.mic_rounded,
          title: 'Gapiring',
          text: isDesktop
              ? 'Istalgan dasturda $hk bosing yoki suzuvchi tugmani bosing.'
              : 'Suzuvchi tugmani bosib turing yoki ilovadagi katta tugmadan foydalaning.',
        ),
        const _Bullet(
          icon: Icons.auto_awesome_rounded,
          title: 'Gemini matnga aylantiradi',
          text:
              'Lotin yoki Kirill, tinish belgilari bilan. Ruscha va inglizcha so‘zlar o‘z holicha qoladi.',
        ),
        _Bullet(
          icon: isDesktop
              ? Icons.keyboard_rounded
              : Icons.content_paste_rounded,
          title: isDesktop ? 'Kursor turgan joyga yoziladi' : 'Buferga tushadi',
          text: isDesktop
              ? 'Matn siz yozayotgan joyga avtomatik qo‘yiladi va buferda ham qoladi.'
              : 'Matn avtomatik nusxalanadi — istalgan chatga joylang.',
        ),
        const _Bullet(
          icon: Icons.history_rounded,
          title: 'Tarix va ulashish',
          text:
              'Har bir yozuv saqlanadi: ovozli xabar yoki ovoz + matnni ulashish mumkin.',
        ),
      ],
    );
  }
}

class _ApiKeyStep extends StatefulWidget {
  const _ApiKeyStep();
  @override
  State<_ApiKeyStep> createState() => _ApiKeyStepState();
}

class _ApiKeyStepState extends State<_ApiKeyStep> {
  final _ctl = TextEditingController();
  bool _testing = false;
  String? _error;
  bool _ok = false;
  bool? _existingOk;

  @override
  void initState() {
    super.initState();
    final k = AppState.instance.settings.value.activeKey;
    if (k != null) _checkExisting(k.key);
  }

  Future<void> _checkExisting(String key) async {
    final err = await Gemini.testKey(key);
    if (mounted) setState(() => _existingOk = err == null);
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final t = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (t != null && t.isNotEmpty) setState(() => _ctl.text = t);
  }

  Future<void> _test({bool saveAnyway = false}) async {
    final key = _ctl.text.trim();
    if (key.isEmpty) return;
    setState(() {
      _testing = true;
      _error = null;
    });
    final err = saveAnyway ? null : await Gemini.testKey(key);
    if (!mounted) return;
    if (err == null) {
      final ctl = AppState.instance.settings;
      final exists = ctl.value.keys.where((k) => k.key == key).toList();
      if (exists.isEmpty) {
        await ctl.addKey('Mening kalitim', key);
      }
      final added = ctl.value.keys.lastWhere((k) => k.key == key);
      await ctl.setActiveKey(added.id);
    }
    setState(() {
      _testing = false;
      _ok = err == null;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final active = AppState.instance.settings.value.activeKey;
    return _StepScaffold(
      icon: Icons.key_rounded,
      title: 'Gemini API kaliti',
      subtitle:
          'Ovoz Google Gemini orqali ishlaydi. Kalit bepul va 1 daqiqada olinadi. U faqat shu qurilmada saqlanadi.',
      children: [
        if (active != null && _existingOk != null && !_ok)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: (_existingOk! ? Brand.mint : Brand.coral).withValues(
                alpha: 0.12,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  _existingOk!
                      ? Icons.check_circle_rounded
                      : Icons.info_rounded,
                  color: _existingOk! ? Brand.mint : Brand.coral,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _existingOk!
                        ? '“${active.name}” kaliti ishlayapti — bu qadamni o‘tkazib yuborishingiz mumkin.'
                        : '“${active.name}” kaliti ishlamayapti. Quyidagicha yangisini qo‘shing.',
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
              ],
            ),
          ),
        _NumStep(
          n: 1,
          title: 'Google AI Studio’ni oching',
          child: Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => launchUrl(
                Uri.parse(kApiKeyUrl),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('aistudio.google.com/apikey'),
            ),
          ),
        ),
        const _NumStep(
          n: 2,
          title: 'Google akkauntingiz bilan kiring',
          child: Text(
            'So‘ng «Create API key» (API kalit yaratish) tugmasini bosing va kalitni nusxalang.',
          ),
        ),
        _NumStep(
          n: 3,
          title: 'Kalitni shu yerga joylang',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _ctl,
                onSubmitted: (_) => _test(),
                decoration: InputDecoration(
                  hintText: 'AIza…',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Joylash',
                    icon: const Icon(Icons.content_paste_rounded),
                    onPressed: _paste,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  FilledButton.icon(
                    onPressed: _testing ? null : _test,
                    icon: _testing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_rounded, size: 18),
                    label: const Text('Tekshirish va saqlash'),
                  ),
                  const SizedBox(width: 10),
                  if (_ok)
                    const Row(
                      children: [
                        Icon(Icons.check_circle_rounded, color: Brand.mint),
                        SizedBox(width: 4),
                        Text(
                          'Kalit ishlayapti!',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Brand.mint,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: cs.error, fontSize: 12.5),
                ),
                TextButton(
                  onPressed: () => _test(saveAnyway: true),
                  child: const Text('Baribir saqlash'),
                ),
              ],
            ],
          ),
        ),
        Text(
          'Keyinroq Sozlamalar → API kalitlar bo‘limidan bir nechta kalit qo‘shish va almashtirish mumkin.',
          style: TextStyle(
            fontSize: 12.5,
            color: cs.onSurface.withValues(alpha: 0.55),
          ),
        ),
      ],
    );
  }
}

class _NumStep extends StatelessWidget {
  const _NumStep({required this.n, required this.title, required this.child});
  final int n;
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              gradient: Brand.gradient,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$n',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3, bottom: 8),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionsStep extends StatefulWidget {
  const _PermissionsStep();
  @override
  State<_PermissionsStep> createState() => _PermissionsStepState();
}

class _PermissionsStepState extends State<_PermissionsStep> {
  bool? _mic;
  bool _trusted = true;
  bool _wayland = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _refresh();
    if (Platform.isMacOS) {
      _poll = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final t = await DesktopBridge.instance.isTrusted();
    final w = await DesktopBridge.instance.isWayland();
    if (mounted) {
      setState(() {
        _trusted = t;
        _wayland = w;
      });
    }
    if (t != DesktopController.instance.trusted)
      DesktopController.instance.refreshTrust();
  }

  Future<void> _askMic() async {
    final r = VoiceRecorder();
    final ok = await r.hasPermission();
    await r.dispose();
    if (mounted) setState(() => _mic = ok);
  }

  @override
  Widget build(BuildContext context) {
    final paste = Platform.isMacOS ? '⌘V' : 'Ctrl+V';
    return _StepScaffold(
      icon: Icons.shield_rounded,
      title: 'Ruxsatlar',
      subtitle: 'Ovoz faqat siz yozishni boshlaganingizda mikrofonni yoqadi.',
      children: [
        _PermRow(
          icon: Icons.mic_rounded,
          title: 'Mikrofon',
          text: 'Gapirganingizni yozib olish uchun.',
          ok: _mic,
          action: 'Ruxsat berish',
          onTap: _askMic,
        ),
        if (Platform.isMacOS)
          _PermRow(
            icon: Icons.keyboard_alt_rounded,
            title: 'Universal kirish (Accessibility)',
            text:
                'Matnni kursor turgan joyga qo‘yish va kursorni topish uchun. '
                'Tizim sozlamalarida Ovoz’ni yoqing (ruxsatsiz ham ishlaydi — matnni $paste bilan joylaysiz).',
            ok: _trusted,
            action: 'Sozlamalarni ochish',
            onTap: () async {
              await DesktopBridge.instance.isTrusted(prompt: true);
              await DesktopBridge.instance.openAccessibilitySettings();
            },
          ),
        if (Platform.isLinux && _wayland)
          const _Note(
            text:
                'Wayland sessiyasi: tizim boshqa dasturlarga avtomatik joylash va global yorliqlarni cheklaydi. '
                'Matn buferga tushadi — Ctrl+V bilan joylang. Yorliq ishlamasa, tizim sozlamalarida '
                '“ovoz --toggle” buyrug‘iga o‘z yorlig‘ingizni bog‘lang.',
          ),
        if (Platform.isWindows)
          const _Note(
            text:
                'Windows mikrofon ruxsati: Sozlamalar → Maxfiylik → Mikrofon → “Ish stoli ilovalariga ruxsat”.',
          ),
      ],
    );
  }
}

class _PermRow extends StatelessWidget {
  const _PermRow({
    required this.icon,
    required this.title,
    required this.text,
    required this.ok,
    required this.action,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String text;
  final bool? ok;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: cs.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    text,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: cs.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (ok == true)
              const Icon(Icons.check_circle_rounded, color: Brand.mint)
            else
              FilledButton.tonal(onPressed: onTap, child: Text(action)),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Brand.coral.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: Brand.coral, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutStep extends StatelessWidget {
  const _ShortcutStep();
  @override
  Widget build(BuildContext context) {
    final c = DesktopController.instance;
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final hk = hotkeyLabel(c.hotKey);
        return _StepScaffold(
          icon: Icons.keyboard_rounded,
          title: 'Yorliq: $hk',
          subtitle:
              'Shu birikma istalgan dasturda ishlaydi — brauzer, Telegram, Word, kod muharriri…',
          children: [
            Center(child: _Keycap(text: hk)),
            const SizedBox(height: 22),
            _Bullet(
              icon: Icons.text_fields_rounded,
              title: '1. Kursorni qo‘ying',
              text: 'Matn yoziladigan joyni bosing.',
            ),
            _Bullet(
              icon: Icons.mic_rounded,
              title: '2. $hk bosing va gapiring',
              text: 'Kursor yonida animatsiya chiqadi. Esc — bekor qilish.',
            ),
            _Bullet(
              icon: Icons.check_circle_rounded,
              title: '3. Yana $hk bosing',
              text: 'Matn kursor turgan joyga yoziladi va buferda ham qoladi.',
            ),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => showHotkeyDialog(context),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Yorliqni o‘zgartirish'),
                ),
              ],
            ),
            if (c.hotkeyError != null) ...[
              const SizedBox(height: 8),
              Text(
                c.hotkeyError!,
                style: TextStyle(color: cs.error, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'Ekran chekkasidagi suzuvchi tugmani bosish ham mumkin. Uni sudrab joyini o‘zgartirasiz, '
              'pastki o‘rtaga olib borsangiz yashirinadi.',
              style: TextStyle(
                fontSize: 12.5,
                color: cs.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Keycap extends StatelessWidget {
  const _Keycap({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: BoxDecoration(
        gradient: Brand.gradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Brand.indigo.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
        ),
      ),
    );
  }
}
