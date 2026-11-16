import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/ui.dart';
import 'group_detail_screen.dart';

/// Riwayat kelompok mahasiswa (halaman tersendiri), dikelompokkan per mata kuliah.
class MhsHistoryScreen extends StatefulWidget {
  const MhsHistoryScreen({super.key});

  @override
  State<MhsHistoryScreen> createState() => _MhsHistoryScreenState();
}

class _MhsHistoryScreenState extends State<MhsHistoryScreen> {
  String? _filter;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final records = [
      for (final g in app.myGroups)
        if (app.courseOrNull(g.courseId) != null) g,
    ]..sort((a, b) => b.date.compareTo(a.date));
    final courseIds = <String>[];
    for (final r in records) {
      if (!courseIds.contains(r.courseId)) courseIds.add(r.courseId);
    }
    final filter = courseIds.contains(_filter) ? _filter : null;
    final shown = filter == null ? courseIds : [filter];
    var i = 0;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          children: [
            Reveal(
              index: i++,
              child: const Text('Riwayat Kelompok',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.15)),
            ),
            const SizedBox(height: 6),
            Reveal(
              index: i++,
              child: Text('Dikelompokkan per mata kuliah dan dosen.',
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
                          label: app.courseById(id).name,
                          selected: filter == id,
                          onTap: () => setState(() => _filter = id),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (courseIds.length > 1) const SizedBox(height: 18),
            if (records.isEmpty)
              Reveal(
                index: i++,
                child: const AppCard(
                  child: EmptyState(
                    icon: Icons.history_rounded,
                    title: 'Belum ada riwayat',
                    message:
                        'Setelah dosen membagi kelompok atau kamu join lewat PIN, riwayatnya muncul di sini.',
                  ),
                ),
              ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: Curves.easeOutCubic,
              child: Column(
                key: ValueKey(filter ?? 'all'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var c = 0; c < shown.length; c++)
                    _CourseSection(
                      courseId: shown[c],
                      records: [
                        for (final r in records)
                          if (r.courseId == shown[c]) r,
                      ],
                      baseIndex: c * 3,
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

class _CourseSection extends StatelessWidget {
  const _CourseSection(
      {required this.courseId, required this.records, required this.baseIndex});
  final String courseId;
  final List<MyGroupRecord> records;
  final int baseIndex;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final course = app.courseById(courseId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Reveal(
            index: baseIndex,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(course.name,
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w800)),
            ),
          ),
          Reveal(
            index: baseIndex + 1,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('Dosen pengampu: ${course.lecturer}',
                  style: TextStyle(fontSize: 15, color: context.muted)),
            ),
          ),
          for (var k = 0; k < records.length; k++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Reveal(
                index: baseIndex + 2 + k,
                child: _RecordCard(record: records[k]),
              ),
            ),
        ],
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record});
  final MyGroupRecord record;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => pushFull<void>(
        context,
        GroupDetailScreen(
          courseId: record.courseId,
          groupName: record.groupName,
          memberCount: record.memberCount,
          fromSession: record.fromSession,
          gacha: record.gacha,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Pill(
                  record.gacha ? 'Gacha Otomatis' : 'Pilih Sendiri',
                  tone: record.gacha ? Tone.indigo : Tone.yellow,
                ),
                const SizedBox(height: 10),
                Text(record.displayName,
                    style: const TextStyle(
                        fontSize: 21, fontWeight: FontWeight.w800, height: 1.15)),
                const SizedBox(height: 4),
                Text('${record.memberCount} anggota · ${fmtDate(record.date)}',
                    style: TextStyle(fontSize: 15.5, color: context.muted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.muted, size: 28),
        ],
      ),
    );
  }
}
