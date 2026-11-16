import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/ui.dart';
import 'group_detail_screen.dart';
import 'reminder_utils.dart';
import 'task_detail_screen.dart';

/// Detail mata kuliah untuk mahasiswa: tab Tugas (Aktif / Diterima) dan Kelompok.
class CourseTasksScreen extends StatefulWidget {
  const CourseTasksScreen({super.key, required this.courseId});
  final String courseId;

  @override
  State<CourseTasksScreen> createState() => _CourseTasksScreenState();
}

class _CourseTasksScreenState extends State<CourseTasksScreen> {
  int _tab = 0; // 0 = Tugas, 1 = Kelompok
  bool _showAccepted = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final course = app.courseOrNull(widget.courseId);
    if (course == null) return const Scaffold(body: SizedBox.shrink());
    final all = app.tasksFor(widget.courseId);
    final active = all.where((t) => !app.acceptedForMe(t)).toList();
    final accepted = all.where(app.acceptedForMe).toList();
    final shown = _showAccepted ? accepted : active;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ValueListenableBuilder<DateTime>(
          valueListenable: app.minuteTick,
          builder: (context, now, _) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
              children: [
                Reveal(
                  index: 0,
                  child: ScreenHeader(
                    title: course.name,
                    subtitle: 'Dosen: ${course.lecturer}',
                    onBack: () => Navigator.of(context).maybePop(),
                  ),
                ),
                const SizedBox(height: 16),
                Reveal(
                  index: 1,
                  child: SegmentedToggle(
                    labels: const ['Tugas', 'Kelompok'],
                    index: _tab,
                    onChanged: (v) => setState(() => _tab = v),
                  ),
                ),
                const SizedBox(height: 14),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.03),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: _tab == 0
                      ? _TasksTab(
                          key: ValueKey('tasks-$_showAccepted'),
                          now: now,
                          activeCount: active.length,
                          acceptedCount: accepted.length,
                          showAccepted: _showAccepted,
                          onFilter: (v) => setState(() => _showAccepted = v),
                          tasks: shown,
                        )
                      : _GroupsTab(
                          key: const ValueKey('groups'),
                          courseId: widget.courseId,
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

class _TasksTab extends StatelessWidget {
  const _TasksTab({
    super.key,
    required this.now,
    required this.activeCount,
    required this.acceptedCount,
    required this.showAccepted,
    required this.onFilter,
    required this.tasks,
  });
  final DateTime now;
  final int activeCount;
  final int acceptedCount;
  final bool showAccepted;
  final ValueChanged<bool> onFilter;
  final List<TaskItem> tasks;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            FilterChipPill(
              label: 'Aktif · $activeCount',
              selected: !showAccepted,
              onTap: () => onFilter(false),
            ),
            const SizedBox(width: 8),
            FilterChipPill(
              label: 'Diterima · $acceptedCount',
              selected: showAccepted,
              onTap: () => onFilter(true),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text('Hanya tugas kelompok yang tampil di sini.',
            style: TextStyle(fontSize: 15, color: context.muted)),
        const SizedBox(height: 12),
        if (tasks.isEmpty)
          AppCard(
            child: EmptyState(
              icon: showAccepted
                  ? Icons.inbox_rounded
                  : Icons.celebration_rounded,
              title: showAccepted ? 'Belum ada yang diterima' : 'Tidak ada tugas aktif',
              message: showAccepted
                  ? 'Tugas yang sudah diterima dosen akan muncul di sini.'
                  : 'Santai dulu, semua tugas kelompokmu sudah beres.',
            ),
          ),
        for (var k = 0; k < tasks.length; k++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Reveal(
              index: k,
              child: _TaskCard(task: tasks[k], now: now, accepted: showAccepted),
            ),
          ),
        const SizedBox(height: 4),
        Reveal(
          index: tasks.length + 1,
          child: showAccepted
              ? const InfoBanner(
                  icon: Icons.info_outline_rounded,
                  text:
                      'Tugas yang sudah diterima dosen tidak mengirim pengingat atau tanda telat. Jika penerimaan dibatalkan, tugas kembali ke Aktif.',
                )
              : const InfoBanner(
                  text:
                      'Kamu diingatkan 3 hari dan 24 jam sebelum deadline. Pengingat berhenti saat dosen menerima tugas kelompokmu.',
                ),
        ),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, required this.now, required this.accepted});
  final TaskItem task;
  final DateTime now;
  final bool accepted;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final d = task.deadline.difference(now);
    final acceptedAt = app.acceptedAtForMe(task);
    final green = toneOf(context, Tone.green).fg;

    return AppCard(
      onTap: () => pushFull<void>(context, TaskDetailScreen(taskId: task.id)),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(task.title,
                    style: const TextStyle(
                        fontSize: 18.5, fontWeight: FontWeight.w800, height: 1.2)),
              ),
              const SizedBox(width: 8),
              if (accepted)
                const Pill('Diterima', tone: Tone.green, icon: Icons.check_rounded)
              else
                Pill(remainingLabel(d), tone: remainingTone(d)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 18, color: context.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Deadline: ${fmtDateTime(task.deadline)}',
                    style: TextStyle(fontSize: 15, color: context.muted)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          app.myGroupNameForTask(task) != null
              ? Pill('Kelompokmu: ${app.myGroupNameForTask(task)}',
                  tone: Tone.indigo, icon: Icons.groups_2_rounded, fontSize: 12.5)
              : const Pill('Belum masuk kelompok untuk tugas ini',
                  tone: Tone.yellow, icon: Icons.info_outline_rounded, fontSize: 12.5),
          const SizedBox(height: 12),
          Divider(height: 1, color: context.border.withOpacity(0.5)),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                accepted
                    ? Icons.check_rounded
                    : Icons.notifications_none_rounded,
                size: 18,
                color: accepted ? green : context.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  accepted
                      ? 'Diterima dosen ${acceptedAt == null ? '' : fmtDayMonth(acceptedAt)} · pengingat dihentikan'
                      : reminderSummary(now, task.deadline),
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: accepted
                        ? green
                        : (now.isAfter(task.deadline)
                            ? AppColors.danger
                            : context.accent),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupsTab extends StatelessWidget {
  const _GroupsTab({super.key, required this.courseId});
  final String courseId;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final recs = app.myGroups.where((g) => g.courseId == courseId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    if (recs.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.groups_2_rounded,
          title: 'Belum punya kelompok',
          message:
              'Kelompokmu muncul di sini setelah dosen membagi atau kamu join lewat PIN.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Kelompokmu di mata kuliah ini.',
            style: TextStyle(fontSize: 15, color: context.muted)),
        const SizedBox(height: 12),
        for (var k = 0; k < recs.length; k++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Reveal(
              index: k,
              child: AppCard(
                onTap: () => pushFull<void>(
                  context,
                  GroupDetailScreen(
                    courseId: courseId,
                    groupName: recs[k].groupName,
                    memberCount: recs[k].memberCount,
                    fromSession: recs[k].fromSession,
                    gacha: recs[k].gacha,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Pill(
                            recs[k].gacha ? 'Gacha Otomatis' : 'Pilih Sendiri',
                            tone: recs[k].gacha ? Tone.indigo : Tone.yellow,
                          ),
                          const SizedBox(height: 10),
                          Text(recs[k].displayName,
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text(
                              '${recs[k].memberCount} anggota · ${fmtDate(recs[k].date)}',
                              style: TextStyle(fontSize: 15, color: context.muted)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        color: context.muted, size: 28),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
