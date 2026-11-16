import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../utils/format.dart';
import '../../theme/app_theme.dart';
import '../../utils/draw_label.dart';
import '../../widgets/ui.dart';
import 'draw_picker.dart';
import 'task_edit_sheet.dart';

class TasksDeadlineScreen extends StatefulWidget {
  const TasksDeadlineScreen({super.key, required this.courseId});
  final String courseId;

  @override
  State<TasksDeadlineScreen> createState() => _TasksDeadlineScreenState();
}

class _TasksDeadlineScreenState extends State<TasksDeadlineScreen> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  DateTime? _deadline;
  String? _drawId;
  bool _drawTouched = false; // belum disentuh = otomatis pakai pembagian terbaru

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _edit(TaskItem t) async {
    final ok = await showTaskEditSheet(context, t);
    if (ok == true && mounted) showToast(context, 'Tugas diperbarui');
  }

  Future<void> _delete(TaskItem t) async {
    final app = AppScope.of(context);
    final ok = await confirmDialog(
      context,
      title: 'Hapus tugas?',
      message:
          '"${t.title}" beserta status penerimaan tiap kelompok akan dihapus. Mahasiswa diberi tahu.',
      confirmLabel: 'Hapus',
      danger: true,
    );
    if (!ok || !mounted) return;
    final err = await app.deleteTask(t.id);
    if (!mounted) return;
    showToast(context, err ?? 'Tugas dihapus', error: err != null);
  }

  Future<void> _pick() async {
    final app = AppScope.of(context);
    final d = await pickDateTime(
        context, _deadline ?? app.now.add(const Duration(days: 3)), app.now);
    if (d != null) setState(() => _deadline = d);
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    if (_title.text.trim().isEmpty) {
      showToast(context, 'Isi nama tugas dulu', error: true);
      return;
    }
    if (_deadline == null) {
      showToast(context, 'Pilih tanggal dan jam deadline', error: true);
      return;
    }
    if (_deadline!.isBefore(app.now)) {
      showToast(context, 'Deadline harus setelah waktu sekarang', error: true);
      return;
    }
    final title = _title.text.trim();
    final err = await app.saveTask(
      courseId: widget.courseId,
      title: title,
      deadline: _deadline!,
      note: _note.text,
      drawId: _drawTouched
          ? _drawId
          : (app.drawsFor(widget.courseId).isEmpty
              ? null
              : app.drawsFor(widget.courseId).first.id),
    );
    if (!mounted) return;
    if (err != null) {
      showToast(context, err, error: true);
      return;
    }
    showToast(context, 'Deadline "$title" tersimpan');
    setState(() {
      _title.clear();
      _note.clear();
      _deadline = null;
      _drawTouched = false;
      _drawId = null;
    });
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final course = app.courseOrNull(widget.courseId);
    if (course == null) return const Scaffold(body: SizedBox.shrink());
    final tasks = app.tasksFor(widget.courseId);
    final now = app.now;
    var i = 0;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 32),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Reveal(
              index: i++,
              child: ScreenHeader(
                title: 'Tugas & Deadline',
                subtitle: course.name,
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: i++,
              child: Text('Ketuk tugas untuk mengedit, atau ikon tempat sampah untuk menghapus.',
                  style: TextStyle(fontSize: 15, color: context.muted)),
            ),
            const SizedBox(height: 14),
            if (tasks.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: Icons.event_note_rounded,
                  title: 'Belum ada tugas',
                  message: 'Tambahkan tugas pertama lewat form di bawah.',
                ),
              ),
            for (final t in tasks)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Reveal(
                  index: i++,
                  child: AppCard(
                    onTap: () => _edit(t),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.title,
                                  style: const TextStyle(
                                      fontSize: 18, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text('Deadline: ${fmtDateTime(t.deadline)}',
                                  style: TextStyle(
                                      fontSize: 15, color: context.muted)),
                              const SizedBox(height: 6),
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
                        const SizedBox(width: 8),
                        Pill(
                          remainingLabel(t.deadline.difference(now)),
                          tone: remainingTone(t.deadline.difference(now)),
                        ),
                        IconButton(
                          tooltip: 'Hapus tugas',
                          icon: Icon(Icons.delete_outline_rounded,
                              color: context.muted),
                          onPressed: () => _delete(t),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Reveal(
              index: i++,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Tambah Tugas Baru',
                        style:
                            TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Nama tugas',
                      hint: 'Contoh: Laporan Progres',
                      controller: _title,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 14),
                    PickerField(
                      label: 'Deadline',
                      hint: 'Pilih tanggal & jam',
                      value:
                          _deadline == null ? null : fmtDateTime(_deadline!),
                      icon: Icons.calendar_month_rounded,
                      onTap: _pick,
                    ),
                    const SizedBox(height: 14),
                    DrawPickerField(
                      courseId: widget.courseId,
                      value: _drawTouched
                          ? _drawId
                          : (app.drawsFor(widget.courseId).isEmpty
                              ? null
                              : app.drawsFor(widget.courseId).first.id),
                      onChanged: (v) => setState(() {
                        _drawTouched = true;
                        _drawId = v;
                      }),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Catatan untuk mahasiswa (opsional)',
                      hint: 'Tulis ketentuan tugas...',
                      controller: _note,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 16),
                    PrimaryButton(label: 'Simpan Tugas', onPressed: _save),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text('Mahasiswa dan notifikasi otomatis diperbarui.',
                style: TextStyle(fontSize: 15, color: context.muted)),
          ],
        ),
      ),
    );
  }
}
