import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/draw_label.dart';
import '../../utils/format.dart';
import '../../widgets/ui.dart';
import 'accept_tasks_screen.dart';
import 'students_screen.dart';
import 'task_edit_sheet.dart';
import 'tasks_deadline_screen.dart';

class DosenCourseDetail extends StatelessWidget {
  const DosenCourseDetail({super.key, required this.courseId});
  final String courseId;

  Future<void> _edit(BuildContext context, AppState app, Course course) async {
    final name = await showInputSheet(
      context,
      title: 'Edit mata kuliah',
      subtitle: 'Ubah nama mata kuliah. Mahasiswa akan diberi tahu.',
      label: 'Nama mata kuliah',
      hint: 'Contoh: Pemrograman Web',
      button: 'Simpan Perubahan',
      initial: course.name,
    );
    if (name == null || !context.mounted) return;
    if (name.trim() == course.name) return;
    final err = await app.updateCourse(course.id, name: name);
    if (!context.mounted) return;
    showToast(context, err ?? 'Mata kuliah diperbarui', error: err != null);
  }

  Future<void> _taskMenu(
      BuildContext context, AppState app, TaskItem t, String action) async {
    if (action == 'edit') {
      final ok = await showTaskEditSheet(context, t);
      if (ok == true && context.mounted) showToast(context, 'Tugas diperbarui');
      return;
    }
    final sure = await confirmDialog(
      context,
      title: 'Hapus tugas?',
      message:
          '"${t.title}" beserta status penerimaan tiap kelompok akan dihapus. Mahasiswa diberi tahu.',
      confirmLabel: 'Hapus',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final err = await app.deleteTask(t.id);
    if (!context.mounted) return;
    showToast(context, err ?? 'Tugas dihapus', error: err != null);
  }

  Future<void> _regenerate(
      BuildContext context, AppState app, Course course) async {
    final ok = await confirmDialog(
      context,
      title: 'Buat ulang kode?',
      message:
          'Kode lama tidak bisa dipakai lagi untuk bergabung. Mahasiswa yang sudah terdaftar tidak terpengaruh.',
      confirmLabel: 'Buat ulang',
    );
    if (!ok || !context.mounted) return;
    final err =
        await app.updateCourse(course.id, name: course.name, regenerateCode: true);
    if (!context.mounted) return;
    showToast(context, err ?? 'Kode baru dibuat', error: err != null);
  }

  Future<void> _delete(BuildContext context, AppState app, Course course) async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus mata kuliah?',
      message:
          '${course.name} beserta tugas, hasil pembagian kelompok, dan sesi join-nya akan dihapus permanen. Mahasiswa dikeluarkan dari mata kuliah ini.',
      confirmLabel: 'Hapus',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    final err = await app.deleteCourse(course.id);
    if (!context.mounted) return;
    if (err != null) {
      showToast(context, err, error: true);
      return;
    }
    showToast(context, 'Mata kuliah dihapus');
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final course = app.courseOrNull(courseId);
    // mata kuliah baru saja dihapus: layar ini sedang ditutup
    if (course == null) return const Scaffold(body: SizedBox.shrink());
    final tasks = app.tasksFor(courseId);
    final now = app.now;
    var i = 0;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          children: [
            Reveal(
              index: i++,
              child: ScreenHeader(
                title: 'Mata Kuliah Saya',
                subtitle: 'Bagikan kode agar mahasiswa masuk otomatis.',
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(height: 18),
            Reveal(
              index: i++,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Pill(course.name),
                    const SizedBox(height: 14),
                    Text('Kode mata kuliah',
                        style: TextStyle(fontSize: 16, color: context.muted)),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        course.code,
                        style: TextStyle(
                          fontSize: 40,
                          letterSpacing: 6,
                          fontWeight: FontWeight.w800,
                          color: context.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label: 'Bagikan Kode',
                      icon: Icons.share_rounded,
                      outlined: true,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(
                          text:
                              'Gabung ${course.name} di Teman Kelompok. Kode mata kuliah: ${course.code}',
                        ));
                        showToast(context, 'Kode disalin, tempel ke grup kelas');
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: PrimaryButton(
                            label: 'Edit',
                            icon: Icons.edit_rounded,
                            outlined: true,
                            onPressed: () => _edit(context, app, course),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: PrimaryButton(
                            label: 'Hapus',
                            icon: Icons.delete_outline_rounded,
                            outlined: true,
                            onPressed: () => _delete(context, app, course),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Pressable(
                        onTap: () => _regenerate(context, app, course),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text('Buat ulang kode',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: context.accent)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: i++,
              child: PrimaryButton(
                label: 'Atur Tugas & Deadline',
                icon: Icons.event_available_rounded,
                onPressed: () => pushFull<void>(
                    context, TasksDeadlineScreen(courseId: courseId)),
              ),
            ),
            if (tasks.isNotEmpty) ...[
              const SizedBox(height: 24),
              Reveal(
                index: i++,
                child: const Text('Tugas Kelompok',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 12),
              for (final t in tasks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Reveal(
                    index: i++,
                    child: AppCard(
                      onTap: () => pushFull<void>(
                          context, AcceptTasksScreen(taskId: t.id)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(t.title,
                                    style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800)),
                              ),
                              const SizedBox(width: 8),
                              _Status(task: t, now: now),
                              PopupMenuButton<String>(
                                icon: Icon(Icons.more_vert_rounded,
                                    color: context.muted),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18)),
                                onSelected: (a) => _taskMenu(context, app, t, a),
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                      value: 'edit', child: Text('Edit tugas')),
                                  PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Hapus tugas',
                                          style: TextStyle(
                                              color: AppColors.danger))),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text('Deadline: ${fmtDateTime(t.deadline)}',
                              style: TextStyle(
                                  fontSize: 15, color: context.muted)),
                          const SizedBox(height: 12),
                          ProgressBar(
                            value: t.groups.isEmpty
                                ? 0
                                : t.acceptedCount / t.groups.length,
                            height: 8,
                          ),
                          const SizedBox(height: 8),
                          Text(
                              '${t.acceptedCount} dari ${t.groups.length} kelompok diterima',
                              style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.accent)),
                          const SizedBox(height: 8),
                          Pill(
                              app.drawOrNull(t.drawId) == null
                                  ? 'Seluruh kelas'
                                  : drawLabel(app.drawOrNull(t.drawId)!),
                              tone: Tone.indigo,
                              icon: Icons.groups_2_rounded,
                              fontSize: 12.5),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 24),
            Reveal(
              index: i++,
              child: const Text('Mahasiswa',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 12),
            Reveal(
              index: i++,
              child: AppCard(
                onTap: () => pushFull<void>(
                    context, StudentsScreen(courseId: courseId)),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                          color: context.softIndigo, shape: BoxShape.circle),
                      child: Icon(Icons.groups_rounded,
                          color: context.accent, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${course.students.length} mahasiswa terdaftar',
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Pill(
                                  'Izin ${app.presenceCount(courseId, Presence.izin)}',
                                  tone: Tone.yellow),
                              Pill(
                                  'Sakit ${app.presenceCount(courseId, Presence.sakit)}',
                                  tone: Tone.red),
                              if (course.students.any((s) => s.resetRequested))
                                const Pill('Minta reset sandi',
                                    tone: Tone.gray, icon: Icons.key_rounded),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text('Cari, atur kehadiran, dan kelola mahasiswa',
                              style: TextStyle(
                                  fontSize: 14, color: context.muted)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        color: context.muted, size: 28),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.task, required this.now});
  final TaskItem task;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final allDone = task.groups.isNotEmpty && task.acceptedCount == task.groups.length;
    if (allDone) return const Pill('Semua diterima', tone: Tone.green);
    final d = task.deadline.difference(now);
    return Pill(remainingLabel(d), tone: remainingTone(d));
  }
}
