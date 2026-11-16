import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/ui.dart';
import 'course_tasks_screen.dart';

/// Tab "Matkul": semua mata kuliah yang diikuti mahasiswa.
class MhsCoursesScreen extends StatelessWidget {
  const MhsCoursesScreen({super.key});

  Future<void> _addCourse(BuildContext context, AppState app) async {
    final code = await showInputSheet(
      context,
      title: 'Tambah mata kuliah',
      subtitle: 'Masukkan kode mata kuliah dari dosenmu.',
      label: 'Kode mata kuliah',
      hint: 'Contoh: MK-7QX2',
      button: 'Tambahkan',
      caps: TextCapitalization.characters,
    );
    if (code == null || !context.mounted) return;
    final err = await app.addCourseByCode(code);
    if (!context.mounted) return;
    if (err != null) {
      showToast(context, err, error: true);
    } else {
      showToast(context, 'Ditambahkan: ${app.lastAdded.join(', ')}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final courses = app.myCourses;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ValueListenableBuilder<DateTime>(
          valueListenable: app.minuteTick,
          builder: (context, now, _) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
              children: [
                Reveal(
                  index: 0,
                  child: const Text('Mata Kuliah',
                      style: TextStyle(
                          fontSize: 32, fontWeight: FontWeight.w800, height: 1.15)),
                ),
                const SizedBox(height: 8),
                Reveal(
                  index: 1,
                  child: Text(
                    'Semua mata kuliah yang kamu ikuti. Angka tugas hanya menghitung tugas kelompok.',
                    style: TextStyle(fontSize: 17, height: 1.4, color: context.muted),
                  ),
                ),
                const SizedBox(height: 18),
                if (courses.isEmpty)
                  const Reveal(
                    index: 2,
                    child: AppCard(
                      child: EmptyState(
                        icon: Icons.menu_book_rounded,
                        title: 'Belum ada mata kuliah',
                        message:
                            'Tambahkan mata kuliah dengan kode dari dosenmu.',
                      ),
                    ),
                  ),
                for (var c = 0; c < courses.length; c++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Reveal(
                      index: 2 + c,
                      child: _CourseCard(course: courses[c], now: now),
                    ),
                  ),
                Reveal(
                  index: 2 + courses.length,
                  child: PrimaryButton(
                    label: 'Tambah Mata Kuliah (Kode)',
                    icon: Icons.add_rounded,
                    outlined: true,
                    onPressed: () => _addCourse(context, app),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.now});
  final Course course;
  final DateTime now;

  Future<void> _leave(BuildContext context, AppState app) async {
    final ok = await confirmDialog(
      context,
      title: 'Keluar dari mata kuliah?',
      message:
          'Kamu akan keluar dari ${course.name} dan dilepas dari kelompoknya. Untuk bergabung lagi, kamu perlu kode mata kuliah dari dosen.',
      confirmLabel: 'Keluar',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    final err = await app.leaveCourse(course.id);
    if (!context.mounted) return;
    showToast(context, err ?? 'Kamu keluar dari ${course.name}',
        error: err != null);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final active =
        app.tasksFor(course.id).where((t) => !app.acceptedForMe(t)).toList();
    final nearest = active.isEmpty ? null : active.first;
    final d = nearest?.deadline.difference(now);

    return AppCard(
      onTap: () => pushTab<void>(context, CourseTasksScreen(courseId: course.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(child: Pill(course.name, fontSize: 14.5)),
              const Spacer(),
              SizedBox(
                height: 28,
                child: PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.more_vert_rounded, color: context.muted),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  onSelected: (_) => _leave(context, app),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'leave',
                        child: Text('Keluar dari mata kuliah',
                            style: TextStyle(color: AppColors.danger))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text('Dosen: ${course.lecturer}',
              style: TextStyle(fontSize: 15.5, color: context.muted)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  active.isEmpty ? 'Tidak ada tugas aktif' : '${active.length} tugas aktif',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              if (d != null)
                Pill('Terdekat ${remainingLabel(d)}', tone: remainingTone(d))
              else
                const Pill('Aman', tone: Tone.green, icon: Icons.check_rounded),
            ],
          ),
        ],
      ),
    );
  }
}
