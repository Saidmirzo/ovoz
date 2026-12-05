import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../core/app_state.dart';
import '../core/history.dart';
import '../core/share.dart';
import 'theme.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final app = AppState.instance;
  final _search = TextEditingController();

  String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Bugun';
    if (diff == 1) return 'Kecha';
    return DateFormat(
      d.year == now.year ? 'd-MMMM' : 'd-MMMM, y',
      'uz',
    ).format(d);
  }

  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tarixni tozalash'),
        content: const Text(
          'Barcha yozuvlar va audio fayllar o‘chiriladi. Davom etasizmi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Bekor'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('O‘chirish'),
          ),
        ],
      ),
    );
    if (ok == true) await app.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final items = app.history;
          final rows = <Widget>[];
          String? lastDay;
          for (final e in items) {
            final day = _dayLabel(e.createdAt);
            if (day != lastDay) {
              rows.add(SectionLabel(day));
              lastDay = day;
            }
            rows.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _HistoryTile(entry: e),
              ),
            );
          }
          return CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                title: const Text('Tarix'),
                actions: [
                  if (items.isNotEmpty || app.query.isNotEmpty)
                    IconButton(
                      tooltip: 'Tozalash',
                      onPressed: _clearAll,
                      icon: const Icon(Icons.delete_sweep_rounded),
                    ),
                  const SizedBox(width: 8),
                ],
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                sliver: SliverToBoxAdapter(
                  child: TextField(
                    controller: _search,
                    onChanged: app.setQuery,
                    decoration: InputDecoration(
                      hintText: 'Matn bo‘yicha qidirish',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: app.query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _search.clear();
                                app.setQuery('');
                              },
                            ),
                    ),
                  ),
                ),
              ),
              if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            app.query.isEmpty
                                ? Icons.history_rounded
                                : Icons.search_off_rounded,
                            size: 38,
                            color: cs.primary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          app.query.isEmpty
                              ? 'Hali yozuvlar yo‘q'
                              : 'Hech narsa topilmadi',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          app.query.isEmpty
                              ? 'Matnga aylantirilgan ovozlaringiz shu yerda saqlanadi'
                              : 'Boshqa so‘z bilan qidirib ko‘ring',
                          style: TextStyle(
                            color: cs.onSurface.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  sliver: SliverList(delegate: SliverChildListDelegate(rows)),
                ),
            ],
          );
        },
      ),
    );
  }
}

String _dur(int ms) {
  final s = (ms / 1000).round();
  return s < 60 ? '$s s' : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry});
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withValues(alpha: 0.5);
    final e = entry;
    return Dismissible(
      key: ValueKey(e.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: Colors.redAccent,
        ),
      ),
      onDismissed: (_) {
        AppState.instance.delete(e);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('O‘chirildi')));
      },
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showEntrySheet(context, e),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 6, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.isError ? (e.error ?? 'Xatolik') : e.text,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.4,
                          color: e.isError ? Colors.redAccent : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            e.source == 'bubble'
                                ? Icons.bubble_chart_outlined
                                : Icons.phone_android_rounded,
                            size: 14,
                            color: muted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${DateFormat.Hm().format(e.createdAt)}  ·  ${_dur(e.durationMs)}',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (e.isError)
                  IconButton(
                    tooltip: 'Qayta urinish',
                    onPressed: e.hasAudio
                        ? () => AppState.instance.retry(e)
                        : null,
                    icon: const Icon(Icons.refresh_rounded),
                  )
                else ...[
                  IconButton(
                    tooltip: 'Ulashish',
                    onPressed: () => showShareMenu(context, e),
                    icon: Icon(Icons.ios_share_rounded, color: cs.primary, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Nusxalash',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: e.text));
                      HapticFeedback.selectionClick();
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(
                            content: Text('Nusxalandi'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                    },
                    icon: Icon(Icons.copy_rounded, color: cs.primary, size: 20),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void showEntrySheet(BuildContext context, HistoryEntry e) {
  final cs = Theme.of(context).colorScheme;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.92,
      builder: (c, sc) => ListView(
        controller: sc,
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        children: [
          Text(
            DateFormat('d-MMMM, HH:mm', 'uz').format(e.createdAt),
            style: TextStyle(
              color: cs.onSurface.withValues(alpha: 0.55),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          SelectableText(
            e.isError ? (e.error ?? 'Xatolik') : e.text,
            style: TextStyle(
              fontSize: 18,
              height: 1.5,
              color: e.isError ? Colors.redAccent : null,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(
                context,
                Icons.timer_outlined,
                'Davomiyligi ${_dur(e.durationMs)}',
              ),
              if (e.latencyMs > 0)
                _chip(
                  context,
                  Icons.bolt_rounded,
                  '${(e.latencyMs / 1000).toStringAsFixed(1)} s',
                ),
              if (e.model != null)
                _chip(context, Icons.auto_awesome_rounded, e.model!),
              _chip(
                context,
                e.source == 'bubble'
                    ? Icons.bubble_chart_outlined
                    : Icons.phone_android_rounded,
                e.source == 'bubble' ? 'Suzuvchi tugma' : 'Ilova ichida',
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              if (!e.isError)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: e.text));
                      Navigator.pop(c);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Nusxalandi')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Nusxalash'),
                  ),
                ),
              if (e.hasAudio) ...[
                if (!e.isError) const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.pop(c);
                      AppState.instance.retry(e);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Qayta aylantirilmoqda…')),
                      );
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(
                      e.isError ? 'Qayta urinish' : 'Qayta aylantirish',
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(c);
              showShareMenu(context, e);
            },
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text('Ulashish — ovozli xabar yoki ovoz + matn'),
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.pop(c);
              AppState.instance.delete(e);
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('O‘chirish'),
          ),
        ],
      ),
    ),
  );
}

Widget _chip(BuildContext context, IconData i, String t) {
  final cs = Theme.of(context).colorScheme;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: cs.primary.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: 14, color: cs.primary),
        const SizedBox(width: 5),
        Text(
          t,
          style: TextStyle(
            fontSize: 12.5,
            color: cs.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
