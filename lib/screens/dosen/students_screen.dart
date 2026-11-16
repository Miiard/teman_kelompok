import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/presence.dart';
import '../../widgets/ui.dart';

/// Data mahasiswa satu mata kuliah: cari, atur hadir/izin/sakit per tanggal,
/// lihat rekap, bantu reset password, atau keluarkan dari kelas.
class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key, required this.courseId});
  final String courseId;

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  final _search = TextEditingController();
  late DateTime _day = _dateOnly(DateTime.now());
  int _filter = 0; // 0 semua, 1 hadir, 2 izin, 3 sakit

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _isToday => _day == _dateOnly(DateTime.now());

  void _shift(int days) {
    final n = _day.add(Duration(days: days));
    if (n.isAfter(_dateOnly(DateTime.now()))) return;
    HapticFeedback.selectionClick();
    setState(() => _day = n);
  }

  Future<void> _pickDay() async {
    final today = _dateOnly(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: today.subtract(const Duration(days: 180)),
      lastDate: today,
    );
    if (d != null) setState(() => _day = _dateOnly(d));
  }

  String get _dayLabel {
    if (_isToday) return 'Hari ini';
    final y = _dateOnly(DateTime.now()).subtract(const Duration(days: 1));
    if (_day == y) return 'Kemarin';
    return fmtDate(_day);
  }

  Future<void> _set(AppState app, Course c, Student s, Presence p) async {
    HapticFeedback.selectionClick();
    final next = p == app.presenceOf(c.id, s.nim, _day) ? Presence.hadir : p;
    final err = await app.setPresence(c.id, s, next, day: _day);
    if (err != null && mounted) showToast(context, err, error: true);
  }

  Future<void> _onMenu(
      String action, AppState app, Course c, Student s) async {
    switch (action) {
      case 'log':
        await showAppSheet<void>(context, _LogSheet(courseId: c.id, student: s));
      case 'reset':
        final ok = await confirmDialog(
          context,
          title: 'Reset password ${s.name.split(' ').first}?',
          message:
              'Password sementara akan dibuat dan hanya tampil sekali. Sesi login mahasiswa ini akan keluar. Berikan password itu langsung ke mahasiswanya.',
          confirmLabel: 'Buat password',
        );
        if (!ok || !mounted) return;
        final r = await app.resetStudentPassword(c.id, s.nim);
        if (!mounted) return;
        if (r.error != null) {
          showToast(context, r.error!, error: true);
          return;
        }
        await showAppSheet<void>(
            context, _PasswordSheet(name: s.name, password: r.password!));
      case 'kick':
        final sure = await confirmDialog(
          context,
          title: 'Keluarkan mahasiswa?',
          message:
              '${s.name} dikeluarkan dari ${c.name}. Ia juga dilepas dari kelompok dan data izin/sakitnya di mata kuliah ini dihapus.',
          confirmLabel: 'Keluarkan',
          danger: true,
        );
        if (!sure || !mounted) return;
        final err = await app.kickStudent(c.id, s.nim);
        if (!mounted) return;
        showToast(context, err ?? '${s.name} dikeluarkan', error: err != null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final course = app.courseOrNull(widget.courseId);
    if (course == null) return const Scaffold(body: SizedBox.shrink());

    final students = course.students;
    Presence pres(Student s) => app.presenceOf(course.id, s.nim, _day);
    final hadir = students.where((s) => pres(s) == Presence.hadir).length;
    final izin = app.presenceCount(course.id, Presence.izin, _day);
    final sakit = app.presenceCount(course.id, Presence.sakit, _day);
    final q = _search.text.trim().toLowerCase();
    final shown = students.where((s) {
      if (q.isNotEmpty &&
          !s.name.toLowerCase().contains(q) &&
          !s.nim.toLowerCase().contains(q)) {
        return false;
      }
      return switch (_filter) {
        1 => pres(s) == Presence.hadir,
        2 => pres(s) == Presence.izin,
        3 => pres(s) == Presence.sakit,
        _ => true,
      };
    }).toList();
    // yang minta reset kata sandi tampil paling atas
    final requests = students.where((s) => s.resetRequested).length;
    final ordered = [
      ...shown.where((s) => s.resetRequested),
      ...shown.where((s) => !s.resetRequested),
    ];
    var i = 0;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Reveal(
              index: i++,
              child: ScreenHeader(
                title: 'Data Mahasiswa',
                subtitle: '${course.name} · ${students.length} mahasiswa',
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(height: 16),
            Reveal(
              index: i++,
              child: AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                radius: 22,
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded, size: 30),
                      onPressed: () => _shift(-1),
                    ),
                    Expanded(
                      child: Pressable(
                        onTap: _pickDay,
                        child: Column(
                          children: [
                            Text(_dayLabel,
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.calendar_month_rounded,
                                    size: 15, color: context.muted),
                                const SizedBox(width: 5),
                                Text(fmtDate(_day),
                                    style: TextStyle(
                                        fontSize: 14, color: context.muted)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded, size: 30),
                      onPressed: _isToday ? null : () => _shift(1),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Reveal(
              index: i++,
              child: Row(
                children: [
                  Expanded(child: _Stat('Hadir', hadir, Presence.hadir)),
                  const SizedBox(width: 10),
                  Expanded(child: _Stat('Izin', izin, Presence.izin)),
                  const SizedBox(width: 10),
                  Expanded(child: _Stat('Sakit', sakit, Presence.sakit)),
                ],
              ),
            ),
            if (requests > 0) ...[
              const SizedBox(height: 12),
              Reveal(
                index: i++,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: toneOf(context, Tone.yellow).bg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.key_rounded,
                          color: toneOf(context, Tone.yellow).fg),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '$requests mahasiswa minta reset kata sandi. Pilih Reset password di menu titik tiga pada kartunya.',
                          style: TextStyle(
                              fontSize: 14.5,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                              color: toneOf(context, Tone.yellow).fg),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Reveal(
              index: i++,
              child: AppTextField(
                hint: 'Cari nama atau NIM',
                controller: _search,
                prefixIcon: Icons.search_rounded,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  for (final f in [
                    (0, 'Semua'),
                    (1, 'Hadir'),
                    (2, 'Izin'),
                    (3, 'Sakit'),
                  ]) ...[
                    FilterChipPill(
                      label: f.$2,
                      selected: _filter == f.$1,
                      onTap: () => setState(() => _filter = f.$1),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (ordered.isEmpty)
              AppCard(
                child: EmptyState(
                  icon: students.isEmpty
                      ? Icons.groups_rounded
                      : Icons.search_off_rounded,
                  title: students.isEmpty
                      ? 'Belum ada mahasiswa'
                      : 'Tidak ada yang cocok',
                  message: students.isEmpty
                      ? 'Bagikan kode ${course.code} agar mahasiswa bisa masuk.'
                      : 'Coba kata kunci atau filter lain.',
                ),
              ),
            for (var s = 0; s < ordered.length; s++)
              Reveal(
                index: i + (s < 8 ? s : 8),
                dy: 0.08,
                child: StudentPresenceCard(
                  key: ValueKey(ordered[s].nim),
                  student: ordered[s],
                  presence: pres(ordered[s]),
                  totals: app.attendanceTotals(course.id, ordered[s].nim),
                  badge: ordered[s].resetRequested
                      ? const Align(
                          alignment: Alignment.centerLeft,
                          child: Pill('Minta reset kata sandi',
                              tone: Tone.yellow, icon: Icons.key_rounded),
                        )
                      : null,
                  onPresence: (p) => _set(app, course, ordered[s], p),
                  trailing: PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert_rounded, color: context.muted),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                    onSelected: (a) => _onMenu(a, app, course, ordered[s]),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'log', child: Text('Riwayat kehadiran')),
                      PopupMenuItem(
                          value: 'reset', child: Text('Reset password')),
                      PopupMenuItem(
                          value: 'kick',
                          child: Text('Keluarkan dari mata kuliah',
                              style: TextStyle(color: AppColors.danger))),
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

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.p);
  final String label;
  final int value;
  final Presence p;

  @override
  Widget build(BuildContext context) {
    final c = toneOf(context, p.tone);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w700, color: c.fg)),
          AnimatedCount(
            value: value,
            style: TextStyle(
                fontSize: 26, fontWeight: FontWeight.w800, color: c.fg),
          ),
        ],
      ),
    );
  }
}

class _LogSheet extends StatelessWidget {
  const _LogSheet({required this.courseId, required this.student});
  final String courseId;
  final Student student;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final log = app.attendanceLog(courseId, student.nim);
    final t = app.attendanceTotals(courseId, student.nim);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(student.name,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('NIM ${student.nim} · 180 hari terakhir',
            style: TextStyle(color: context.muted)),
        const SizedBox(height: 14),
        Row(
          children: [
            Pill('Izin ${t.izin}', tone: Tone.yellow),
            const SizedBox(width: 8),
            Pill('Sakit ${t.sakit}', tone: Tone.red),
          ],
        ),
        const SizedBox(height: 16),
        if (log.isEmpty)
          Text('Belum ada catatan izin atau sakit.',
              style: TextStyle(fontSize: 15.5, color: context.muted)),
        for (final e in log)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(fmtLongDay(DateTime.parse(e.key)),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                ),
                Pill(e.value.label, tone: e.value.tone),
              ],
            ),
          ),
      ],
    );
  }

  static String fmtLongDay(DateTime d) {
    const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
    return '${days[d.weekday - 1]}, ${fmtDate(d)}';
  }
}

class _PasswordSheet extends StatelessWidget {
  const _PasswordSheet({required this.name, required this.password});
  final String name;
  final String password;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Password sementara',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Untuk $name. Tampil sekali saja, jadi salin sekarang.',
            style: TextStyle(color: context.muted, height: 1.4)),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: context.softIndigo,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(password,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 32,
                letterSpacing: 4,
                fontWeight: FontWeight.w800,
                color: context.accent,
              )),
        ),
        const SizedBox(height: 10),
        Text('Minta mahasiswa menggantinya di Pengaturan setelah masuk.',
            style: TextStyle(fontSize: 14.5, color: context.muted)),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Salin Password',
          icon: Icons.copy_rounded,
          onPressed: () {
            Clipboard.setData(ClipboardData(text: password));
            showToast(context, 'Password disalin');
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}
