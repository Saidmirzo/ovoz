import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'history.dart';
import 'platform.dart';

/// Share a history entry as a voice message, voice + text, or text — from the phone or the computer.
Future<void> showShareMenu(BuildContext context, HistoryEntry e, {Rect? origin}) async {
  final hasText = !e.isError && e.text.trim().isNotEmpty;
  final hasAudio = e.hasAudio;
  // Linux has no system share sheet for files: save the file instead.
  final canShareFiles = !Platform.isLinux;
  final canShareText = !Platform.isLinux;
  final cs = Theme.of(context).colorScheme;

  final options = <(IconData, String, String, Future<void> Function())>[
    if (hasAudio && canShareFiles)
      (Icons.mic_rounded, 'Ovozli xabar', 'Faqat audio fayl', () => _share(context, e, audio: true, text: false, origin: origin)),
    if (hasAudio && hasText && canShareFiles)
      (Icons.library_music_rounded, 'Ovoz + matn', 'Audio fayl va uning matni', () => _share(context, e, audio: true, text: true, origin: origin)),
    if (hasText && canShareText)
      (Icons.notes_rounded, 'Faqat matn', 'Matnni ilovalarga yuborish', () => _share(context, e, audio: false, text: true, origin: origin)),
    if (hasText)
      (Icons.copy_rounded, 'Matnni nusxalash', 'Buferga', () async {
        await Clipboard.setData(ClipboardData(text: e.text));
        if (context.mounted) _snack(context, 'Nusxalandi');
      }),
    if (hasAudio && isDesktop) (Icons.save_alt_rounded, 'Audioni saqlash…', 'Faylni kompyuterga saqlash', () => _saveAudio(context, e)),
    if (hasAudio && isDesktop)
      (Icons.folder_open_rounded, 'Papkada ko‘rsatish', 'Audio fayl turgan papkani ochish',
          () => launchUrl(Uri.file(p.dirname(e.audioPath!)))),
  ];
  if (options.isEmpty) {
    _snack(context, 'Ulashish uchun audio ham, matn ham yo‘q');
    return;
  }

  Widget list(BuildContext c) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (icon, title, sub, run) in options)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: cs.primary.withValues(alpha: 0.12),
              child: Icon(icon, color: cs.primary, size: 20),
            ),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(sub),
            onTap: () {
              Navigator.pop(c);
              run();
            },
          ),
        if (!hasAudio)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text('Audio saqlanmagan (Sozlamalar → Audioni saqlash).',
                style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.55))),
          ),
      ]);

  if (isDesktop) {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ulashish'),
        contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        content: SizedBox(width: 380, child: list(c)),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Yopish'))],
      ),
    );
  } else {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Ulashish', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          list(c),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

Future<void> _share(BuildContext context, HistoryEntry e,
    {required bool audio, required bool text, Rect? origin}) async {
  final box = context.findRenderObject() as RenderBox?;
  final rect = origin ?? (box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null);
  try {
    await SharePlus.instance.share(ShareParams(
      files: audio ? [XFile(e.audioPath!, mimeType: _mime(e.audioPath!))] : null,
      text: text ? e.text : null,
      subject: 'Ovoz',
      sharePositionOrigin: rect,
    ));
  } catch (err) {
    if (context.mounted) _snack(context, 'Ulashib bo‘lmadi: $err');
  }
}

Future<void> _saveAudio(BuildContext context, HistoryEntry e) async {
  final src = File(e.audioPath!);
  final ext = p.extension(src.path);
  final name = 'ovoz_${e.createdAt.toIso8601String().substring(0, 19).replaceAll(':', '-')}$ext';
  final loc = await getSaveLocation(suggestedName: name);
  if (loc == null) return;
  try {
    await src.copy(loc.path);
    if (context.mounted) _snack(context, 'Saqlandi: ${p.basename(loc.path)}');
  } catch (err) {
    if (context.mounted) _snack(context, 'Saqlab bo‘lmadi: $err');
  }
}

String _mime(String path) {
  switch (p.extension(path).toLowerCase()) {
    case '.ogg':
    case '.opus':
      return 'audio/ogg';
    case '.m4a':
    case '.aac':
      return 'audio/mp4';
    case '.wav':
      return 'audio/wav';
    default:
      return 'application/octet-stream';
  }
}

void _snack(BuildContext context, String m) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));
}
