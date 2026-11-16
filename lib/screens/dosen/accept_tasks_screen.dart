import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/draw_label.dart';
import '../../widgets/ui.dart';
import 'gacha_result_screen.dart';
import 'task_edit_sheet.dart';

class AcceptTasksScreen extends StatelessWidget {
  const AcceptTasksScreen({super.key, required this.taskId});
  final String taskId;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final task = app.taskOrNull(taskId);
    final course = task == null ? null : app.courseOrNull(task.courseId);
    if (task == null || course == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final draw = app.drawOrNull(task.drawId);
    final roster = draw?.members;
    final remaining = task.deadline.difference(app.now);
    final total = task.groups.length;
    final done = task.acceptedCount;
    final allDone = total > 0 && done == total;
    var i = 0;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 32),
          children: [
            Reveal(
              index: i++,
              child: ScreenHeader(
                title: 'Terima Tugas',
                subtitle: course.name,
                onBack: () => Navigator.of(context).maybePop(),
                trailing: PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  onSelected: (a) async {
                    if (a == 'edit') {
                      final ok = await showTaskEditSheet(context, task);
                      if (ok == true && context.mounted) {
                        showToast(context, 'Tugas diperbarui');
                      }
                    } else {
                      final sure = await confirmDialog(
                        context,
                        title: 'Hapus tugas?',
                        message:
                            '"${task.title}" beserta status penerimaan tiap kelompok akan dihapus. Mahasiswa diberi tahu.',
                        confirmLabel: 'Hapus',
                        danger: true,
                      );
                      if (!sure || !context.mounted) return;
                      final err = await app.deleteTask(task.id);
                      if (!context.mounted) return;
                      showToast(context, err ?? 'Tugas dihapus', error: err != null);
                      if (err == null) Navigator.of(context).maybePop();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit tugas')),
                    PopupMenuItem(
                        value: 'delete',
                        child: Text('Hapus tugas',
                            style: TextStyle(color: AppColors.danger))),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Reveal(
              index: i++,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(task.title,
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 8),
                        allDone
                            ? const Pill('Selesai', tone: Tone.green)
                            : Pill(remainingLabel(remaining),
                                tone: remainingTone(remaining)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.schedule_rounded,
                            size: 20, color: context.muted),
                        const SizedBox(width: 8),
                        Text('Deadline: ${fmtDateTime(task.deadline)}',
                            style: TextStyle(fontSize: 16, color: context.muted)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Pressable(
                      onTap: (draw == null || draw.groups == null)
                          ? () {}
                          : () => pushFull<void>(
                              context, GachaResultScreen(entry: draw)),
                      child: Row(
                        children: [
                          Icon(Icons.groups_2_rounded,
                              size: 20, color: context.accent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                                draw == null
                                    ? 'Kelompok: seluruh kelas (tanpa pembagian)'
                                    : 'Kelompok dari: ${drawLabel(draw)}',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: context.accent)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ProgressBar(
                            value: total == 0 ? 0 : done / total,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Text('$done dari $total diterima',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: context.accent)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            for (var g = 0; g < task.groups.length; g++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Reveal(
                  index: i++,
                  dy: 0.08,
                  child: _GroupRow(
                    group: task.groups[g],
                    number: g + 1,
                    title: draw != null && draw.meta[g]?.title?.isNotEmpty == true
                        ? draw.meta[g]!.title!
                        : task.groups[g].name,
                    members: (roster != null && g < roster.length)
                        ? [for (final s in roster[g].members) s.name]
                        : const [],
                    onAccept: () {
                      HapticFeedback.mediumImpact();
                      app.setAccepted(task, g, true);
                    },
                    onCancel: () {
                      app.setAccepted(task, g, false);
                      showToast(context, '${task.groups[g].name} kembali aktif',
                          icon: Icons.undo_rounded);
                    },
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Reveal(
              index: i++,
              child: PrimaryButton(
                label: allDone ? 'Semua kelompok sudah diterima' : 'Terima Semua Kelompok',
                icon: Icons.done_all_rounded,
                onPressed: allDone
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        app.acceptAll(task);
                        showToast(context, 'Semua kelompok diterima');
                      },
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Kelompok yang kamu terima tidak lagi mendapat pengingat atau peringatan telat. Mahasiswa diberi tahu lewat notifikasi.',
              style: TextStyle(fontSize: 15, color: context.muted, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupRow extends StatefulWidget {
  const _GroupRow({
    required this.group,
    required this.number,
    required this.title,
    required this.members,
    required this.onAccept,
    required this.onCancel,
  });
  final GroupStatus group;
  final int number;
  final String title;
  final List<String> members;
  final VoidCallback onAccept;
  final VoidCallback onCancel;

  @override
  State<_GroupRow> createState() => _GroupRowState();
}

class _GroupRowState extends State<_GroupRow> {
  bool _open = false;

  GroupStatus get group => widget.group;
  int get number => widget.number;
  VoidCallback get onAccept => widget.onAccept;
  VoidCallback get onCancel => widget.onCancel;

  @override
  Widget build(BuildContext context) {
    final ok = group.accepted;
    final green = toneOf(context, Tone.green);
    final indigo = toneOf(context, Tone.indigo);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      radius: 24,
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: ok ? green.bg : indigo.bg,
              shape: BoxShape.circle,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, anim) =>
                  ScaleTransition(scale: anim, child: child),
              child: ok
                  ? Icon(Icons.check_rounded,
                      key: const ValueKey('ok'), color: green.fg, size: 30)
                  : Center(
                      key: const ValueKey('num'),
                      child: Text('$number',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: indigo.fg)),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title,
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w800)),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    ok
                        ? 'Diterima · pengingat berhenti'
                        : '${group.size} anggota · belum diterima',
                    key: ValueKey(ok),
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.3,
                      fontWeight: ok ? FontWeight.w600 : FontWeight.w400,
                      color: ok ? green.fg : context.muted,
                    ),
                  ),
                ),
                if (widget.members.isNotEmpty)
                  Pressable(
                    onTap: () => setState(() => _open = !_open),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(_open ? 'Sembunyikan anggota' : 'Lihat anggota',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: context.accent)),
                    ),
                  ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topLeft,
                  child: _open
                      ? Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final n in widget.members)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: Text('• $n',
                                      style: const TextStyle(
                                          fontSize: 14.5, height: 1.25)),
                                ),
                            ],
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: ok
                ? Pressable(
                    key: const ValueKey('cancel'),
                    onTap: onCancel,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 12),
                      child: Text('Batalkan',
                          style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: context.muted)),
                    ),
                  )
                : Pressable(
                    key: const ValueKey('accept'),
                    onTap: onAccept,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 22, vertical: 14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF12A594), AppColors.primaryDeep],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Text('Terima',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
