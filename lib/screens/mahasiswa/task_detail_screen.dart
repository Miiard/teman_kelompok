import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/avatar.dart';
import '../../widgets/ui.dart';
import 'reminder_utils.dart';

/// Detail tugas kelompok: countdown hidup, jadwal pengingat, catatan dosen.
class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({super.key, required this.taskId});
  final String taskId;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final task = app.taskOrNull(taskId);
    final course = task == null ? null : app.courseOrNull(task.courseId);
    if (task == null || course == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final group = app.myGroupNameForTask(task);
    final record = app.myRecordForTask(task);
    final accepted = app.acceptedForMe(task);

    return Scaffold(
      body: SafeArea(
        child: ValueListenableBuilder<DateTime>(
          valueListenable: app.minuteTick,
          builder: (context, now, _) {
            final left = task.deadline.difference(now);
            final overdue = left.isNegative;
            final safe = overdue ? Duration.zero : left;
            final days = safe.inDays;
            final hours = safe.inHours % 24;
            final minutes = safe.inMinutes % 60;

            final Widget statusPill = accepted
                ? const Pill('Diterima dosen',
                    tone: Tone.green, icon: Icons.check_rounded)
                : overdue
                    ? const Pill('Terlambat', tone: Tone.red)
                    : const Pill('Menunggu diterima dosen', tone: Tone.yellow);

            return ListView(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
              children: [
                Reveal(
                  index: 0,
                  child: ScreenHeader(
                    title: task.title,
                    subtitle: group == null
                        ? course.name
                        : '${course.name} · $group',
                    onBack: () => Navigator.of(context).maybePop(),
                  ),
                ),
                const SizedBox(height: 18),
                Reveal(
                  index: 1,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(child: statusPill),
                            const Spacer(),
                            if (!accepted)
                              Pill(remainingLabel(left), tone: remainingTone(left)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text('Deadline',
                            style: TextStyle(fontSize: 15.5, color: context.muted)),
                        const SizedBox(height: 2),
                        Text(fmtLongDate(task.deadline),
                            style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                height: 1.25)),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                                child: _CountTile(
                                    value: days, label: 'hari', dim: accepted)),
                            const SizedBox(width: 10),
                            Expanded(
                                child: _CountTile(
                                    value: hours, label: 'jam', dim: accepted)),
                            const SizedBox(width: 10),
                            Expanded(
                                child: _CountTile(
                                    value: minutes,
                                    label: 'menit',
                                    dim: accepted)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Reveal(
                  index: 2,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Jadwal pengingat',
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 16),
                        _buildTimeline(context, now, task, accepted),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Reveal(
                  index: 3,
                  child: InfoBanner(
                    text: accepted
                        ? 'Dosen sudah menerima tugas kelompokmu, jadi semua pengingat dan peringatan telat sudah dihentikan.'
                        : 'Semua pengingat dan peringatan telat berhenti otomatis begitu dosen menerima tugas kelompokmu.',
                  ),
                ),
                const SizedBox(height: 14),
                Reveal(
                  index: 4,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Kelompokmu untuk tugas ini',
                            style: TextStyle(
                                fontSize: 19, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        if (task.drawId == null)
                          Text('Tugas ini untuk seluruh kelas, tanpa pembagian kelompok.',
                              style: TextStyle(
                                  fontSize: 15, height: 1.4, color: context.muted))
                        else if (record == null)
                          Text(
                              'Kamu belum masuk kelompok pada pembagian untuk tugas ini. Hubungi dosenmu.',
                              style: TextStyle(
                                  fontSize: 15, height: 1.4, color: context.muted))
                        else ...[
                          Text('${record.displayName} · ${record.memberCount} anggota',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: context.accent)),
                          const SizedBox(height: 12),
                          for (final m in record.members)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  UserAvatar(name: m.name, path: m.avatar, size: 36),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(m.name,
                                        style: const TextStyle(
                                            fontSize: 16, fontWeight: FontWeight.w600)),
                                  ),
                                  if ((record.leaderNim ?? record.members.first.nim) ==
                                      m.nim)
                                    const Icon(Icons.star_rounded,
                                        color: Color(0xFFF5B301), size: 22),
                                ],
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Reveal(
                  index: 4,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Catatan Dosen',
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Text(
                          task.note.isEmpty
                              ? 'Belum ada catatan dari dosen.'
                              : task.note,
                          style: TextStyle(
                              fontSize: 16, height: 1.45, color: context.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTimeline(
      BuildContext context, DateTime now, TaskItem task, bool accepted) {
    final h3 = reminderH3Time(task.deadline);
    final h24 = reminder24Time(task.deadline);
    final overdue = now.isAfter(task.deadline);

    final sentH3 = !now.isBefore(h3);
    final sent24 = !now.isBefore(h24);

    final steps = <_Step>[
      _Step(
        title: 'Pengingat H-3',
        subtitle: sentH3
            ? 'Terkirim ${fmtDayMonthTime(h3)}'
            : accepted
                ? 'Dihentikan · tugas sudah diterima'
                : 'Dijadwalkan ${fmtDayMonthTime(h3)}',
        state: sentH3
            ? _StepState.done
            : accepted
                ? _StepState.stopped
                : _StepState.pending,
      ),
      _Step(
        title: 'Pengingat 24 jam sebelum',
        subtitle: sent24
            ? 'Terkirim ${fmtDayMonthTime(h24)}'
            : accepted
                ? 'Dihentikan · tugas sudah diterima'
                : 'Dijadwalkan ${fmtDayMonthTime(h24)}',
        state: sent24
            ? _StepState.done
            : accepted
                ? _StepState.stopped
                : _StepState.pending,
      ),
      _Step(
        title: 'Peringatan telat',
        subtitle: accepted
            ? 'Tidak akan muncul karena tugas sudah diterima'
            : overdue
                ? 'Dosen belum menerima tugas ini setelah deadline'
                : 'Hanya muncul jika dosen belum menerima tugas setelah deadline',
        state: accepted
            ? _StepState.stopped
            : overdue
                ? _StepState.alert
                : _StepState.optional,
      ),
    ];

    return Column(
      children: [
        for (var k = 0; k < steps.length; k++)
          _TimelineRow(step: steps[k], last: k == steps.length - 1, index: k),
      ],
    );
  }
}

enum _StepState { done, pending, optional, alert, stopped }

class _Step {
  const _Step({required this.title, required this.subtitle, required this.state});
  final String title;
  final String subtitle;
  final _StepState state;
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.step, required this.last, required this.index});
  final _Step step;
  final bool last;
  final int index;

  @override
  Widget build(BuildContext context) {
    final dim = step.state == _StepState.stopped;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                _Dot(state: step.state, delay: 250 + index * 220),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2.5,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      decoration: BoxDecoration(
                        color: step.state == _StepState.done
                            ? AppColors.primary.withOpacity(0.5)
                            : context.border.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title,
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: dim ? context.muted : context.ink)),
                  const SizedBox(height: 2),
                  Text(step.subtitle,
                      style: TextStyle(
                          fontSize: 14.5,
                          height: 1.35,
                          color: step.state == _StepState.alert
                              ? AppColors.danger
                              : context.muted)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.state, required this.delay});
  final _StepState state;
  final int delay;

  @override
  Widget build(BuildContext context) {
    const size = 28.0;
    Widget dot;
    switch (state) {
      case _StepState.done:
        dot = Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
              color: AppColors.primary, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 18),
        );
        break;
      case _StepState.alert:
        dot = Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
              color: AppColors.danger, shape: BoxShape.circle),
          child: const Icon(Icons.priority_high_rounded,
              color: Colors.white, size: 18),
        );
        break;
      case _StepState.pending:
        dot = Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.primary, width: 2.4),
          ),
        );
        break;
      case _StepState.optional:
      case _StepState.stopped:
        dot = CustomPaint(
          size: const Size(size, size),
          painter: _DashedCircle(context.muted.withOpacity(0.7)),
        );
        break;
    }
    // muncul bergantian dengan efek membal kecil
    return _PopIn(delay: delay, child: dot);
  }
}

class _PopIn extends StatefulWidget {
  const _PopIn({required this.child, required this.delay});
  final Widget child;
  final int delay;

  @override
  State<_PopIn> createState() => _PopInState();
}

class _PopInState extends State<_PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: CurvedAnimation(parent: _c, curve: Curves.elasticOut),
      child: widget.child,
    );
  }
}

class _DashedCircle extends CustomPainter {
  _DashedCircle(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    final r = (size.shortestSide - 2.2) / 2;
    final path = Path()
      ..addOval(Rect.fromCircle(center: size.center(Offset.zero), radius: r));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 4.5), p);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCircle old) => old.color != color;
}

class _CountTile extends StatelessWidget {
  const _CountTile({required this.value, required this.label, required this.dim});
  final int value;
  final String label;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: context.softIndigo,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            switchInCurve: Curves.easeOutBack,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.45),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            ),
            child: Text(
              '$value',
              key: ValueKey(value),
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                height: 1.1,
                color: dim ? context.muted : context.accent,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 14.5, color: context.muted)),
        ],
      ),
    );
  }
}
