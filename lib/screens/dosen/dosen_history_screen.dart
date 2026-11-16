import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/ui.dart';
import 'gacha_result_screen.dart';

/// Riwayat pembagian kelompok milik dosen (halaman tersendiri, terpisah dari beranda).
class DosenHistoryScreen extends StatefulWidget {
  const DosenHistoryScreen({super.key});

  @override
  State<DosenHistoryScreen> createState() => _DosenHistoryScreenState();
}

class _DosenHistoryScreenState extends State<DosenHistoryScreen> {
  String? _filter;

  Future<void> _onMenu(
      BuildContext context, AppState app, GachaEntry e, String action) async {
    if (action == 'lock') {
      final err = await app.setDrawLocked(e, !e.locked);
      if (!context.mounted) return;
      showToast(context, err ?? (e.locked ? 'Hasil dikunci' : 'Kunci dibuka'),
          error: err != null, icon: Icons.lock_rounded);
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'Hapus hasil pembagian?',
      message:
          'Hasil ${e.courseName} (${e.groupCount} kelompok) dihapus dari riwayat dosen dan mahasiswa. Tugas yang memakainya menjadi untuk seluruh kelas. Tindakan ini tidak bisa dibatalkan.',
      confirmLabel: 'Hapus',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    final err = await app.deleteDraw(e.id!);
    if (!context.mounted) return;
    showToast(context, err ?? 'Hasil dihapus', error: err != null);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final all = app.dosenHistory;
    final courseIds = <String>[];
    for (final e in all) {
      if (!courseIds.contains(e.courseId)) courseIds.add(e.courseId);
    }
    final filter = courseIds.contains(_filter) ? _filter : null;
    final history = filter == null ? all : [for (final e in all) if (e.courseId == filter) e];
    var i = 0;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          children: [
            Reveal(
              index: i++,
              child: const Text('Riwayat Pembagian',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.15)),
            ),
            const SizedBox(height: 6),
            Reveal(
              index: i++,
              child: Text('Semua hasil gacha dan sesi join, terbaru di atas.',
                  style: TextStyle(fontSize: 17, color: context.muted)),
            ),
            const SizedBox(height: 16),
            if (courseIds.length > 1)
              Reveal(
                index: i++,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: [
                      FilterChipPill(
                        label: 'Semua',
                        selected: filter == null,
                        onTap: () => setState(() => _filter = null),
                      ),
                      for (final id in courseIds) ...[
                        const SizedBox(width: 8),
                        FilterChipPill(
                          label: app.courseOrNull(id)?.name ?? '-',
                          selected: filter == id,
                          onTap: () => setState(() => _filter = id),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (courseIds.length > 1) const SizedBox(height: 16),
            if (history.isEmpty)
              Reveal(
                index: i++,
                child: const AppCard(
                  child: EmptyState(
                    icon: Icons.history_rounded,
                    title: 'Belum ada riwayat',
                    message:
                        'Hasil gacha dan sesi join yang sudah kamu simpan akan tampil di sini.',
                  ),
                ),
              ),
            for (final e in history)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Reveal(
                  index: i++,
                  child: AppCard(
                    onTap: e.groups == null
                        ? null
                        : () => pushFull<void>(context, GachaResultScreen(entry: e)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  Pill(e.gacha ? 'Gacha Otomatis' : 'Pilih Sendiri',
                                      tone: e.gacha ? Tone.indigo : Tone.yellow),
                                  if (e.locked)
                                    const Pill('Terkunci',
                                        tone: Tone.gray, icon: Icons.lock_rounded),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(e.courseName,
                                  style: const TextStyle(
                                      fontSize: 20, fontWeight: FontWeight.w800, height: 1.2)),
                              const SizedBox(height: 4),
                              Text('${e.groupCount} kelompok · ${fmtDate(e.date)}',
                                  style: TextStyle(fontSize: 15.5, color: context.muted)),
                            ],
                          ),
                        ),
                        if (e.id != null)
                          PopupMenuButton<String>(
                            icon: Icon(Icons.more_vert_rounded, color: context.muted),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18)),
                            onSelected: (a) => _onMenu(context, app, e, a),
                            itemBuilder: (_) => [
                              if (e.gacha)
                                PopupMenuItem(
                                    value: 'lock',
                                    child: Text(e.locked ? 'Buka kunci' : 'Kunci hasil')),
                              const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Hapus dari riwayat',
                                      style: TextStyle(color: AppColors.danger))),
                            ],
                          ),
                        if (e.groups != null)
                          Icon(Icons.chevron_right_rounded, color: context.muted, size: 28),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
