import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/ui.dart';
import 'draw_picker.dart';

/// Lembar ubah tugas: nama, deadline, dan catatan. Mengembalikan true bila tersimpan.
Future<bool?> showTaskEditSheet(BuildContext context, TaskItem task) =>
    showAppSheet<bool>(context, _TaskEditBody(task: task));

class _TaskEditBody extends StatefulWidget {
  const _TaskEditBody({required this.task});
  final TaskItem task;

  @override
  State<_TaskEditBody> createState() => _TaskEditBodyState();
}

class _TaskEditBodyState extends State<_TaskEditBody> {
  late final _title = TextEditingController(text: widget.task.title);
  late final _note = TextEditingController(text: widget.task.note);
  late DateTime _deadline = widget.task.deadline;
  late String? _drawId = widget.task.drawId;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final app = AppScope.of(context);
    final d = await pickDateTime(context, _deadline, app.now);
    if (d != null) setState(() => _deadline = d);
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Nama tugas wajib diisi.');
      return;
    }
    setState(() => _saving = true);
    final err = await app.updateTask(widget.task.id,
        title: _title.text,
        deadline: _deadline,
        note: _note.text,
        drawId: _drawId);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Edit tugas',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Mahasiswa mendapat notifikasi. Mengganti pembagian mengulang status penerimaan dari awal.',
            style: TextStyle(color: context.muted)),
        const SizedBox(height: 18),
        AppTextField(
          label: 'Nama tugas',
          controller: _title,
          errorText: _error,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: 14),
        PickerField(
          label: 'Deadline',
          hint: 'Pilih tanggal & jam',
          value: fmtDateTime(_deadline),
          icon: Icons.calendar_month_rounded,
          onTap: _pick,
        ),
        const SizedBox(height: 14),
        DrawPickerField(
          courseId: widget.task.courseId,
          value: _drawId,
          onChanged: (v) => setState(() => _drawId = v),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Catatan (opsional)',
          controller: _note,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Simpan Perubahan',
          loading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
