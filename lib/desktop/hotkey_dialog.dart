import 'package:flutter/material.dart';
import 'package:hotkey_manager/hotkey_manager.dart';

import '../core/app_state.dart';
import 'desktop_controller.dart';

/// Lets the user press a new global shortcut. The current one is paused meanwhile.
Future<void> showHotkeyDialog(BuildContext context) async {
  final c = DesktopController.instance;
  HotKey? recorded;
  String? error;
  try {
    await hotKeyManager.unregisterAll();
  } catch (_) {}
  if (!context.mounted) return;
  final save = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Yozish yorlig‘i'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Klaviaturada yangi birikmani bosing. Kamida bitta Ctrl / Alt / Shift / ⌘ tugmasi bo‘lsin.',
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Theme.of(
                      ctx,
                    ).colorScheme.primary.withValues(alpha: 0.4),
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: HotKeyRecorder(
                  initalHotKey: c.hotKey,
                  onHotKeyRecorded: (h) => setState(() {
                    recorded = h;
                    error = (h.modifiers ?? const []).isEmpty
                        ? 'Modifikator tugmasi kerak (Ctrl, Alt, Shift yoki ⌘).'
                        : null;
                  }),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.error,
                    fontSize: 12.5,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Standart: ${hotkeyLabel(DesktopController.defaultHotKey())}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(
                    ctx,
                  ).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await AppState.instance.settings.update(
                (s) => s.copyWith(clearHotkey: true),
              );
              if (ctx.mounted) Navigator.pop(ctx, false);
            },
            child: const Text('Standartga qaytarish'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Bekor qilish'),
          ),
          FilledButton(
            onPressed: recorded == null || error != null
                ? null
                : () => Navigator.pop(ctx, true),
            child: const Text('Saqlash'),
          ),
        ],
      ),
    ),
  );
  if (save == true && recorded != null) {
    final h = recorded!;
    await AppState.instance.settings.update(
      (s) => s.copyWith(
        hotkey: HotKey(
          key: h.key,
          modifiers: h.modifiers,
          scope: HotKeyScope.system,
        ).toJson(),
      ),
    );
  }
  await c.registerHotKey();
}
