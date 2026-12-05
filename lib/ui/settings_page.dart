import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/gemini.dart';
import '../core/native_bridge.dart';
import '../core/platform.dart';
import '../core/settings.dart';
import '../desktop/desktop_bridge.dart';
import '../desktop/desktop_controller.dart';
import '../desktop/hotkey_dialog.dart';
import 'theme.dart';
import 'tour.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ctl = AppState.instance.settings;
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: ctl,
        builder: (context, _) {
          final s = ctl.value;
          final cs = Theme.of(context).colorScheme;
          return CustomScrollView(
            slivers: [
              const SliverAppBar(pinned: true, title: Text('Sozlamalar')),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const SectionLabel('Natija'),
                    _Group(
                      children: [
                        _SwitchRow(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: 'Natija oynasini ko‘rsatish',
                          subtitle: 'Yozib bo‘lgach tugma yonida matn chiqadi',
                          value: s.showResult,
                          onChanged: (v) =>
                              ctl.update((x) => x.copyWith(showResult: v)),
                        ),
                        _SwitchRow(
                          icon: Icons.content_paste_rounded,
                          title: 'Avtomatik nusxalash',
                          subtitle: 'Matn darhol buferga saqlanadi',
                          value: s.autoCopy,
                          onChanged: (v) =>
                              ctl.update((x) => x.copyWith(autoCopy: v)),
                        ),
                        _Row(
                          icon: Icons.timer_outlined,
                          title: 'Oyna yopilishi',
                          trailing: const SizedBox.shrink(),
                          bottom: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: SegmentedButton<int>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(value: 4, label: Text('4 s')),
                                ButtonSegment(value: 8, label: Text('8 s')),
                                ButtonSegment(value: 15, label: Text('15 s')),
                                ButtonSegment(value: 0, label: Text('Qo‘lda')),
                              ],
                              selected: {s.autoHideSec},
                              onSelectionChanged: (v) => ctl.update(
                                (x) => x.copyWith(autoHideSec: v.first),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SectionLabel('Matn'),
                    _Group(
                      children: [
                        _Row(
                          icon: Icons.translate_rounded,
                          title: 'Yozuv',
                          trailing: SegmentedButton<String>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: 'latin',
                                label: Text('Lotin'),
                              ),
                              ButtonSegment(
                                value: 'cyrillic',
                                label: Text('Кирилл'),
                              ),
                            ],
                            selected: {s.script},
                            onSelectionChanged: (v) =>
                                ctl.update((x) => x.copyWith(script: v.first)),
                          ),
                        ),
                        if (s.script == 'latin')
                          _Row(
                            icon: Icons.format_quote_rounded,
                            title: 'Tutuq belgisi',
                            subtitle: s.apostrophe == 'simple'
                                ? 'o\'zbek — klaviaturadagidek'
                                : 'oʻzbek — rasmiy imlo',
                            trailing: SegmentedButton<String>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: 'simple',
                                  label: Text("o'"),
                                ),
                                ButtonSegment(
                                  value: 'official',
                                  label: Text('oʻ'),
                                ),
                              ],
                              selected: {s.apostrophe},
                              onSelectionChanged: (v) => ctl.update(
                                (x) => x.copyWith(apostrophe: v.first),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SectionLabel('API kalitlar'),
                    _Group(
                      children: [
                        for (final k in s.keys)
                          _KeyRow(k: k, active: s.activeKey?.id == k.id),
                        _Row(
                          icon: Icons.add_rounded,
                          iconColor: cs.primary,
                          title: 'Yangi kalit qo‘shish',
                          titleColor: cs.primary,
                          onTap: () => showKeyDialog(context),
                        ),
                        _SwitchRow(
                          icon: Icons.swap_horiz_rounded,
                          title: 'Zaxira kalitlardan foydalanish',
                          subtitle:
                              'Limit tugasa yoki kalit ishlamasa, keyingisiga o‘tadi',
                          value: s.keyFallback,
                          onChanged: (v) =>
                              ctl.update((x) => x.copyWith(keyFallback: v)),
                        ),
                      ],
                    ),
                    const SectionLabel('Model'),
                    _Group(
                      children: [
                        for (final m in kModels)
                          _Row(
                            icon: s.model == m.id
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            iconColor: s.model == m.id ? cs.primary : null,
                            title: m.title,
                            subtitle: m.subtitle,
                            onTap: () =>
                                ctl.update((x) => x.copyWith(model: m.id)),
                          ),
                      ],
                    ),
                    if (isDesktop) ...[
                      const SectionLabel('Kompyuterda yozish'),
                      ListenableBuilder(
                        listenable: DesktopController.instance,
                        builder: (context, _) {
                          final dc = DesktopController.instance;
                          return _Group(
                            children: [
                              _Row(
                                icon: Icons.keyboard_rounded,
                                title: 'Yozish yorlig‘i',
                                subtitle:
                                    dc.hotkeyError ??
                                    'Bosing — yozish, yana bosing — tugatish. Esc — bekor qilish',
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cs.primary.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    hotkeyLabel(dc.hotKey),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: cs.primary,
                                    ),
                                  ),
                                ),
                                onTap: () => showHotkeyDialog(context),
                              ),
                              _SwitchRow(
                                icon: Icons.input_rounded,
                                title: 'Kursor joyiga yozish',
                                subtitle:
                                    'Matnni yozayotgan joyingizga avtomatik qo‘yadi',
                                value: s.pasteAtCursor,
                                onChanged: (v) => ctl.update(
                                  (x) => x.copyWith(pasteAtCursor: v),
                                ),
                              ),
                              _SwitchRow(
                                icon: Icons.near_me_rounded,
                                title: 'Kursor yonida ko‘rsatish',
                                subtitle:
                                    'Animatsiya va natija matn kursori yonida chiqadi',
                                value: s.nearCursor,
                                onChanged: (v) => ctl.update(
                                  (x) => x.copyWith(nearCursor: v),
                                ),
                              ),
                              _SwitchRow(
                                icon: Icons.bubble_chart_rounded,
                                title: 'Suzuvchi tugma',
                                subtitle:
                                    'Doim ekranda turadi. O‘chiq bo‘lsa — faqat yorliq bosilganda chiqadi',
                                value: s.desktopBubble,
                                onChanged: (v) => ctl.update(
                                  (x) => x.copyWith(desktopBubble: v),
                                ),
                              ),
                              if (Theme.of(context).platform ==
                                  TargetPlatform.macOS)
                                _Row(
                                  icon: Icons.admin_panel_settings_rounded,
                                  title: 'Accessibility ruxsati',
                                  subtitle: dc.trusted
                                      ? 'Berilgan — matn kursor joyiga yoziladi'
                                      : 'Berilmagan — matn faqat buferga tushadi (⌘V)',
                                  trailing: dc.trusted
                                      ? const Icon(
                                          Icons.check_circle_rounded,
                                          color: Brand.mint,
                                        )
                                      : const Icon(Icons.chevron_right_rounded),
                                  onTap: () async {
                                    await DesktopBridge.instance.isTrusted(
                                      prompt: true,
                                    );
                                    await DesktopBridge.instance
                                        .openAccessibilitySettings();
                                    await dc.refreshTrust();
                                  },
                                ),
                              _Row(
                                icon: Icons.power_settings_new_rounded,
                                title: 'Ovoz’dan butunlay chiqish',
                                subtitle: 'Yorliq va suzuvchi tugma o‘chadi',
                                iconColor: Brand.rose,
                                onTap: dc.quit,
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                    if (NativeBridge.instance.supportsBubble || isDesktop) ...[
                      const SectionLabel('Suzuvchi tugma'),
                      _Group(
                        children: [
                          _Row(
                            icon: Icons.circle_outlined,
                            title: 'O‘lchami',
                            trailing: Text(
                              '${s.bubbleSize} dp',
                              style: TextStyle(
                                color: cs.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                            bottom: Slider(
                              min: 42,
                              max: 72,
                              divisions: 15,
                              value: s.bubbleSize.toDouble().clamp(42, 72),
                              onChanged: (v) => ctl.update(
                                (x) => x.copyWith(bubbleSize: v.round()),
                              ),
                            ),
                          ),
                          _Row(
                            icon: Icons.opacity_rounded,
                            title: 'Chekkadagi shaffoflik',
                            trailing: Text(
                              '${(s.idleOpacity * 100).round()}%',
                              style: TextStyle(
                                color: cs.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                            bottom: Slider(
                              min: 0.3,
                              max: 1,
                              divisions: 7,
                              value: s.idleOpacity.clamp(0.3, 1),
                              onChanged: (v) =>
                                  ctl.update((x) => x.copyWith(idleOpacity: v)),
                            ),
                          ),
                          if (!isDesktop)
                            _SwitchRow(
                              icon: Icons.vibration_rounded,
                              title: 'Tebranish',
                              subtitle: 'Yozish boshlanganda va tugaganda',
                              value: s.haptics,
                              onChanged: (v) =>
                                  ctl.update((x) => x.copyWith(haptics: v)),
                            ),
                        ],
                      ),
                    ],
                    const SectionLabel('Ma’lumotlar'),
                    _Group(
                      children: [
                        _SwitchRow(
                          icon: Icons.audio_file_outlined,
                          title: 'Audioni saqlash',
                          subtitle: 'Keyinroq qayta aylantirish uchun',
                          value: s.saveAudio,
                          onChanged: (v) =>
                              ctl.update((x) => x.copyWith(saveAudio: v)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: TextButton.icon(
                        onPressed: () => Tour.replay?.call(),
                        icon: const Icon(Icons.help_outline_rounded, size: 20),
                        label: const Text('Qo‘llanmani qayta ko‘rish'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: Column(
                        children: [
                          const LogoMark(size: 36),
                          const SizedBox(height: 8),
                          Text(
                            'Ovoz · 1.0.0',
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.45),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0)
        items.add(
          Divider(
            height: 1,
            indent: 58,
            color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
          ),
        );
      items.add(children[i]);
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: items),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.bottom,
    this.iconColor,
    this.titleColor,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? bottom;
  final Color? iconColor;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 24,
                  color: iconColor ?? cs.onSurface.withValues(alpha: 0.65),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: titleColor,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: cs.onSurface.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            if (bottom != null) bottom!,
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => _Row(
    icon: icon,
    title: title,
    subtitle: subtitle,
    onTap: () => onChanged(!value),
    trailing: Switch(value: value, onChanged: onChanged),
  );
}

class _KeyRow extends StatelessWidget {
  const _KeyRow({required this.k, required this.active});
  final ApiKey k;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ctl = AppState.instance.settings;
    return InkWell(
      onTap: () {
        ctl.setActiveKey(k.id);
        HapticFeedback.selectionClick();
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
        child: Row(
          children: [
            Icon(
              active
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: active ? cs.primary : cs.onSurface.withValues(alpha: 0.4),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          k.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (active) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Faol',
                            style: TextStyle(
                              fontSize: 11,
                              color: cs.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    k.masked,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontFamily: 'monospace',
                      color: cs.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (v) async {
                switch (v) {
                  case 'use':
                    ctl.setActiveKey(k.id);
                  case 'test':
                    final m = ScaffoldMessenger.of(context);
                    m.showSnackBar(
                      const SnackBar(
                        content: Text('Tekshirilmoqda…'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                    final err = await Gemini.testKey(k.key);
                    m
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            err == null ? '✓ “${k.name}” ishlayapti' : '✗ $err',
                          ),
                        ),
                      );
                  case 'edit':
                    showKeyDialog(context, existing: k);
                  case 'delete':
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('Kalitni o‘chirish'),
                        content: Text('“${k.name}” o‘chirilsinmi?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c, false),
                            child: const Text('Bekor'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.redAccent,
                            ),
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('O‘chirish'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) ctl.deleteKey(k.id);
                }
              },
              itemBuilder: (_) => [
                if (!active)
                  const PopupMenuItem(
                    value: 'use',
                    child: Text('Shu kalitga o‘tish'),
                  ),
                const PopupMenuItem(value: 'test', child: Text('Tekshirish')),
                const PopupMenuItem(value: 'edit', child: Text('Tahrirlash')),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'O‘chirish',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showKeyDialog(BuildContext context, {ApiKey? existing}) async {
  final ctl = AppState.instance.settings;
  final name = TextEditingController(
    text: existing?.name ?? 'Kalit ${ctl.value.keys.length + 1}',
  );
  final key = TextEditingController(text: existing?.key ?? '');
  String? status;
  bool testing = false;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          24 + MediaQuery.of(c).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              existing == null ? 'Yangi API kalit' : 'Kalitni tahrirlash',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Google AI Studio → Get API key bo‘limidan oling',
              style: TextStyle(
                color: Theme.of(
                  c,
                ).colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: name,
              decoration: const InputDecoration(
                labelText: 'Nomi',
                prefixIcon: Icon(Icons.label_outline_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: key,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
              decoration: InputDecoration(
                labelText: 'API kalit',
                prefixIcon: const Icon(Icons.key_rounded),
                suffixIcon: IconButton(
                  tooltip: 'Joylash',
                  icon: const Icon(Icons.content_paste_rounded),
                  onPressed: () async {
                    final d = await Clipboard.getData('text/plain');
                    if (d?.text != null) key.text = d!.text!.trim();
                  },
                ),
              ),
            ),
            if (status != null) ...[
              const SizedBox(height: 10),
              Text(
                status!,
                style: TextStyle(
                  color: status!.startsWith('✓')
                      ? Brand.mint
                      : Colors.redAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: testing
                        ? null
                        : () async {
                            setState(() {
                              testing = true;
                              status = null;
                            });
                            final err = await Gemini.testKey(key.text);
                            setState(() {
                              testing = false;
                              status = err == null
                                  ? '✓ Kalit ishlayapti'
                                  : '✗ $err';
                            });
                          },
                    child: testing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Tekshirish'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () async {
                      if (key.text.trim().isEmpty) {
                        setState(() => status = '✗ Kalitni kiriting');
                        return;
                      }
                      final n = name.text.trim().isEmpty
                          ? 'Kalit'
                          : name.text.trim();
                      if (existing == null) {
                        await ctl.addKey(n, key.text);
                      } else {
                        await ctl.editKey(existing.id, name: n, key: key.text);
                      }
                      if (c.mounted) Navigator.pop(c);
                    },
                    child: const Text('Saqlash'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
