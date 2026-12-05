import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../ui/theme.dart';
import 'desktop_controller.dart';

/// Custom title bar for the frameless desktop window: drag to move, minimise, close (keeps running).
class DesktopTitleBar extends StatelessWidget {
  const DesktopTitleBar({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = DesktopController.instance;
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: DragToMoveArea(
              child: Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Row(
                  children: [
                    const LogoMark(size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Ovoz',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: cs.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ListenableBuilder(
                      listenable: c,
                      builder: (_, _) => _Chip(text: hotkeyLabel(c.hotKey)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _WinButton(
            icon: Icons.remove_rounded,
            tooltip: 'Yig‘ish',
            onTap: () => windowManager.minimize(),
          ),
          _WinButton(
            icon: Icons.close_rounded,
            tooltip: Platform.isMacOS
                ? 'Yopish (menyu satrida ishlab turadi)'
                : 'Yopish (fonda ishlab turadi)',
            onTap: c.hidePanel,
            danger: true,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: cs.primary,
        ),
      ),
    );
  }
}

class _WinButton extends StatefulWidget {
  const _WinButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.danger = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;
  @override
  State<_WinButton> createState() => _WinButtonState();
}

class _WinButtonState extends State<_WinButton> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = _hover
        ? (widget.danger ? Brand.rose : cs.onSurface.withValues(alpha: 0.08))
        : Colors.transparent;
    final fg = _hover && widget.danger
        ? Colors.white
        : cs.onSurface.withValues(alpha: 0.7);
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 36,
            height: 28,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(widget.icon, size: 18, color: fg),
          ),
        ),
      ),
    );
  }
}
