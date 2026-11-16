import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/draw_label.dart';
import '../../widgets/ui.dart';

/// Pilih pembagian kelompok yang dipakai sebuah tugas. Inilah yang membuat jelas
/// "kelompok untuk tugas yang mana": tiap tugas terikat ke satu pembagian.
class DrawPickerField extends StatelessWidget {
  const DrawPickerField({
    super.key,
    required this.courseId,
    required this.value,
    required this.onChanged,
  });
  final String courseId;
  final String? value; // id pembagian, null = seluruh kelas
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final draws = app.drawsFor(courseId);
    final selected = app.drawOrNull(value);
    final text = value == null
        ? 'Seluruh kelas (tanpa kelompok)'
        : (selected == null ? null : drawLabel(selected));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PickerField(
          label: 'Pembagian kelompok untuk tugas ini',
          hint: 'Pilih pembagian',
          value: text,
          icon: Icons.groups_2_rounded,
          onTap: () async {
            final r = await showAppSheet<({String? id})>(
                context, _DrawSheet(draws: draws, current: value));
            if (r != null) onChanged(r.id);
          },
        ),
        if (draws.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                'Belum ada pembagian untuk mata kuliah ini. Buat lewat tab Cari (gacha) atau Buat (sesi join) agar tugas punya kelompok.',
                style: TextStyle(fontSize: 13.5, height: 1.35, color: context.muted)),
          ),
      ],
    );
  }
}

class _DrawSheet extends StatelessWidget {
  const _DrawSheet({required this.draws, required this.current});
  final List<GachaEntry> draws;
  final String? current;

  @override
  Widget build(BuildContext context) {
    Widget row(String title, String sub, bool selected, String? id) {
      final c = toneOf(context, Tone.indigo);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Pressable(
          onTap: () => Navigator.of(context).pop((id: id)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected ? c.bg : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: selected ? c.fg : context.border, width: selected ? 1.6 : 1.2),
            ),
            child: Row(
              children: [
                Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: selected ? c.fg : context.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(sub, style: TextStyle(fontSize: 13.5, color: context.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Pembagian kelompok',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
            'Tugas memakai kelompok dari pembagian yang dipilih. Jadi untuk tiap tugas jelas siapa satu kelompok.',
            style: TextStyle(color: context.muted, height: 1.4)),
        const SizedBox(height: 16),
        for (final e in draws)
          row(drawLabel(e), '${e.studentCount} mahasiswa${e.locked ? ' · terkunci' : ''}',
              e.id == current, e.id),
        row('Seluruh kelas', 'Tanpa kelompok: semua mahasiswa mengerjakan bersama',
            current == null, null),
      ],
    );
  }
}
