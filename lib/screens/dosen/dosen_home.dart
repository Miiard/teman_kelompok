import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/draw_label.dart';
import '../../utils/format.dart';
import '../../widgets/sky_scene.dart';
import '../../widgets/ui.dart';
import '../shared/home_layout.dart';
import 'accept_tasks_screen.dart';
import 'dosen_course_detail.dart';

/// Beranda dosen: langit hidup + jam + kalender, lalu mata kuliah, tugas aktif, dan notifikasi.
class DosenHome extends StatelessWidget {
  const DosenHome({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final courses = app.dosenCourses;
    final tasks = [
      for (final t in app.tasks)
        if (app.courseOrNull(t.courseId) != null) t,
    ]..sort((a, b) => a.deadline.compareTo(b.deadline));
    final active = tasks
        .where((t) => t.groups.isEmpty || t.acceptedCount < t.groups.length)
        .take(4)
        .toList();
    var i = 4;

    return SkyHome(
      deadlines: deadlineCounts(tasks),
      sections: [
        Reveal(
          index: i++,
          child: HomeSectionTitle('Mata Kuliah',
              subtitle: '${courses.length} mata kuliah yang kamu ampu'),
        ),
        if (courses.isEmpty)
          Reveal(
            index: i++,
            child: const GlassCard(
              child: EmptyState(
                icon: Icons.menu_book_rounded,
                title: 'Belum ada mata kuliah',
                message:
                    'Tambahkan mata kuliah pertamamu. Tiap mata kuliah punya kode sendiri untuk dibagikan ke mahasiswa.',
              ),
            ),
          ),
        for (final c in courses)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Reveal(
              index: i++,
              child: GlassCard(
                onTap: () =>
                    pushTab<void>(context, DosenCourseDetail(courseId: c.id)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Pill(c.name),
                          const SizedBox(height: 10),
                          Text('Kode: ${c.code}',
                              style: TextStyle(fontSize: 15.5, color: context.muted)),
                          Text('${c.students.length} mahasiswa · ${app.tasksFor(c.id).length} tugas',
                              style: TextStyle(fontSize: 15.5, color: context.muted)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: context.muted, size: 28),
                  ],
                ),
              ),
            ),
          ),
        Reveal(
          index: i++,
          child: PrimaryButton(
            label: 'Tambah Mata Kuliah',
            icon: Icons.add_rounded,
            outlined: true,
            onPressed: () async {
              final name = await showInputSheet(
                context,
                title: 'Mata kuliah baru',
                subtitle: 'Mata kuliah ini akan punya kode sendiri.',
                label: 'Nama mata kuliah',
                hint: 'Contoh: Pemrograman Web',
                button: 'Tambahkan',
              );
              if (name == null || !context.mounted) return;
              final err = await app.addDosenCourse(name);
              if (!context.mounted) return;
              showToast(context, err ?? 'Mata kuliah "$name" ditambahkan',
                  error: err != null);
            },
          ),
        ),
        const SizedBox(height: 26),
        Reveal(
          index: i++,
          child: const HomeSectionTitle('Tugas Aktif',
              subtitle: 'Tugas yang kelompoknya belum semua kamu terima'),
        ),
        if (active.isEmpty)
          Reveal(
            index: i++,
            child: GlassCard(
              child: Row(
                children: [
                  Icon(Icons.task_alt_rounded, color: context.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Tidak ada tugas yang menunggu penerimaan.',
                        style: TextStyle(fontSize: 15, color: context.muted)),
                  ),
                ],
              ),
            ),
          ),
        for (final t in active)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Reveal(
              index: i++,
              child: _DosenTaskCard(task: t),
            ),
          ),
      ],
    );
  }
}

class _DosenTaskCard extends StatelessWidget {
  const _DosenTaskCard({required this.task});
  final TaskItem task;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final course = app.courseOrNull(task.courseId);
    final draw = app.drawOrNull(task.drawId);
    final d = task.deadline.difference(app.now);
    return GlassCard(
      onTap: () =>
          pushFull<void>(context, AcceptTasksScreen(taskId: task.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800, color: context.ink)),
              ),
              const SizedBox(width: 8),
              Pill(remainingLabel(d), tone: remainingTone(d)),
            ],
          ),
          const SizedBox(height: 4),
          Text(course?.name ?? '',
              style: TextStyle(fontSize: 14.5, color: context.muted)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Pill(
                  task.groups.isEmpty
                      ? 'Belum ada kelompok'
                      : '${task.acceptedCount} dari ${task.groups.length} diterima',
                  tone: Tone.green,
                  fontSize: 12.5),
              Pill(draw == null ? 'Seluruh kelas' : drawLabel(draw),
                  tone: Tone.indigo, icon: Icons.groups_2_rounded, fontSize: 12.5),
            ],
          ),
        ],
      ),
    );
  }
}
