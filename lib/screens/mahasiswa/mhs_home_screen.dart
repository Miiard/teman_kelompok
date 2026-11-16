import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/photo_actions.dart';
import '../../widgets/sky_scene.dart';
import '../../widgets/ui.dart';
import '../shared/home_layout.dart';
import 'course_tasks_screen.dart';
import 'task_detail_screen.dart';

/// Beranda mahasiswa: langit hidup + jam + kalender, lalu tugas dan kelompokku,
/// mata kuliah, dan notifikasi. Riwayat kelompok ada di tab Riwayat.
class MhsHomeScreen extends StatefulWidget {
  const MhsHomeScreen({super.key});

  @override
  State<MhsHomeScreen> createState() => _MhsHomeScreenState();
}

class _MhsHomeScreenState extends State<MhsHomeScreen> {
  @override
  void initState() {
    super.initState();
    // sapaan selamat datang: sekali saja untuk setiap akun mahasiswa
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final app = AppScope.of(context);
      if (!app.needsWelcome) return;
      await app.markWelcomed();
      if (!mounted) return;
      final wantsPhoto =
          await showAppSheet<bool>(context, _WelcomeSheet(name: app.user!.name));
      if (wantsPhoto == true && mounted) await editProfilePhoto(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final courses = app.myCourses;
    final tasks = [
      for (final t in app.tasks)
        if (app.courseOrNull(t.courseId) != null && !app.acceptedForMe(t)) t,
    ]..sort((a, b) => a.deadline.compareTo(b.deadline));
    final shown = tasks.take(4).toList();
    var i = 4;

    return SkyHome(
      deadlines: deadlineCounts(tasks),
      sections: [
        Reveal(
          index: i++,
          child: const HomeSectionTitle('Tugas & Kelompokku',
              subtitle: 'Kelompokmu bisa berbeda untuk tiap tugas'),
        ),
        if (shown.isEmpty)
          Reveal(
            index: i++,
            child: GlassCard(
              child: Row(
                children: [
                  Icon(Icons.task_alt_rounded, color: context.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Tidak ada tugas yang perlu dikerjakan sekarang.',
                        style: TextStyle(fontSize: 15, color: context.muted)),
                  ),
                ],
              ),
            ),
          ),
        for (final t in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Reveal(index: i++, child: _TaskCard(task: t)),
          ),
        const SizedBox(height: 14),
        Reveal(
          index: i++,
          child: HomeSectionTitle('Mata Kuliah',
              subtitle: courses.isEmpty
                  ? 'Tambah lewat tab Matkul dengan kode dari dosen'
                  : '${courses.length} mata kuliah yang kamu ikuti'),
        ),
        if (courses.isEmpty)
          Reveal(
            index: i++,
            child: const GlassCard(
              child: EmptyState(
                icon: Icons.menu_book_rounded,
                title: 'Belum ada mata kuliah',
                message: 'Masukkan kode mata kuliah dari dosenmu di tab Matkul.',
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
                    pushTab<void>(context, CourseTasksScreen(courseId: c.id)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Pill(c.name),
                          const SizedBox(height: 8),
                          Text('Dosen: ${c.lecturer}',
                              style: TextStyle(fontSize: 15, color: context.muted)),
                          Text(
                              '${app.tasksFor(c.id).where((t) => !app.acceptedForMe(t)).length} tugas aktif',
                              style: TextStyle(fontSize: 15, color: context.muted)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: context.muted, size: 28),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task});
  final TaskItem task;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final course = app.courseOrNull(task.courseId);
    final group = app.myGroupNameForTask(task);
    final d = task.deadline.difference(app.now);
    return GlassCard(
      onTap: () => pushFull<void>(context, TaskDetailScreen(taskId: task.id)),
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
          group != null
              ? Pill('Kelompokmu: $group',
                  tone: Tone.indigo, icon: Icons.groups_2_rounded, fontSize: 12.5)
              : const Pill('Kamu belum masuk kelompok untuk tugas ini',
                  tone: Tone.yellow, icon: Icons.info_outline_rounded, fontSize: 12.5),
        ],
      ),
    );
  }
}

String _firstName(String name) {
  final p = name.trim().split(RegExp(r'\s+'));
  return p.isEmpty || p.first.isEmpty ? name : p.first;
}

class _WelcomeSheet extends StatelessWidget {
  const _WelcomeSheet({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    Widget tip(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: context.softIndigo, shape: BoxShape.circle),
                child: Icon(icon, color: context.accent, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Text(text,
                      style: const TextStyle(fontSize: 15.5, height: 1.35)),
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Center(child: AppLogo(size: 64)),
        const SizedBox(height: 14),
        Center(
          child: Text('Selamat datang, ${_firstName(name)}!',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text('Senang kamu bergabung di Teman Kelompok.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15.5, color: context.muted)),
        ),
        const SizedBox(height: 20),
        tip(Icons.menu_book_rounded,
            'Tambah mata kuliah lewat kode dari dosenmu di tab Matkul.'),
        tip(Icons.groups_rounded,
            'Kelompok dan hasil pembagian muncul otomatis di beranda ini.'),
        tip(Icons.notifications_active_rounded,
            'Deadline tugas dan kabar dari dosen masuk ke notifikasi.'),
        const SizedBox(height: 8),
        PrimaryButton(
          label: 'Pasang Foto Profil',
          icon: Icons.photo_camera_rounded,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: 10),
        PrimaryButton(
          label: 'Mulai',
          outlined: true,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
