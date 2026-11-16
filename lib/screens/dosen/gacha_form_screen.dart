import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/presence.dart';
import '../../widgets/ui.dart';
import 'gacha_manual_screen.dart';
import 'gacha_wheel_screen.dart';

class DosenGachaFormScreen extends StatefulWidget {
  const DosenGachaFormScreen({super.key});

  @override
  State<DosenGachaFormScreen> createState() => _DosenGachaFormScreenState();
}

class _DosenGachaFormScreenState extends State<DosenGachaFormScreen> {
  String? _courseId;
  int _mode = 0; // 0 = jumlah kelompok, 1 = anggota per kelompok
  final _num = TextEditingController();
  final _search = TextEditingController();
  int _filter = 0; // 0 semua, 1 hadir, 2 izin, 3 sakit
  bool _showAll = false;

  @override
  void dispose() {
    _num.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Ketuk status yang sama lagi = kembali hadir. Status tersimpan di server (per hari).
  Future<void> _setStatus(
      AppState app, Course c, Student s, Presence p) async {
    HapticFeedback.selectionClick();
    final next = p == app.presenceOf(c.id, s.nim) ? Presence.hadir : p;
    final err = await app.setPresence(c.id, s, next);
    if (err != null && mounted) showToast(context, err, error: true);
  }

  Course? _course(AppState app) {
    final list = app.dosenCourses;
    if (list.isEmpty) return null;
    return list.firstWhere((c) => c.id == _courseId, orElse: () => list.first);
  }

  /// Hitung jumlah kelompok dari input; null kalau belum valid.
  int? _groupCount(int eligible) {
    final v = int.tryParse(_num.text.trim());
    if (v == null || v <= 0 || eligible == 0) return null;
    return _mode == 0 ? v : (eligible / v).ceil();
  }

  Future<void> _pickCourse(AppState app, Course? current) async {
    final id = await showPicker(
      context,
      title: 'Pilih mata kuliah',
      selected: current?.id,
      options: [
        for (final c in app.dosenCourses)
          PickOption(c.id, c.name, '${c.students.length} mahasiswa'),
      ],
    );
    if (id != null) {
      setState(() {
        _courseId = id;
        _search.clear();
        _filter = 0;
        _showAll = false;
      });
    }
  }

  int? _validate(List<Student> eligible) {
    final n = _groupCount(eligible.length);
    if (n == null) {
      showToast(context,
          _mode == 0 ? 'Isi jumlah kelompok dulu' : 'Isi anggota per kelompok dulu',
          error: true);
      return null;
    }
    if (n > eligible.length) {
      showToast(context, 'Jumlah kelompok melebihi jumlah mahasiswa', error: true);
      return null;
    }
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    return n;
  }

  void _start(Course course, List<Student> eligible) {
    final n = _validate(eligible);
    if (n == null) return;
    pushFull<void>(
      context,
      GachaWheelScreen(course: course, groupCount: n, pool: eligible),
    );
  }

  void _startManual(Course course, List<Student> eligible) {
    final n = _validate(eligible);
    if (n == null) return;
    pushFull<void>(
      context,
      GachaManualScreen(course: course, groupCount: n, pool: eligible),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final course = _course(app);
    final students = course?.students ?? const <Student>[];
    Presence pres(Student s) =>
        course == null ? Presence.hadir : app.presenceOf(course.id, s.nim);
    final eligible =
        students.where((s) => pres(s) == Presence.hadir).toList();
    final izin = course == null ? 0 : app.presenceCount(course.id, Presence.izin);
    final sakit = course == null ? 0 : app.presenceCount(course.id, Presence.sakit);
    final q = _search.text.trim().toLowerCase();
    final matches = students.where((s) {
      if (q.isNotEmpty &&
          !s.name.toLowerCase().contains(q) &&
          !s.nim.toLowerCase().contains(q)) {
        return false;
      }
      switch (_filter) {
        case 1:
          return pres(s) == Presence.hadir;
        case 2:
          return pres(s) == Presence.izin;
        case 3:
          return pres(s) == Presence.sakit;
        default:
          return true;
      }
    }).toList();
    final filtering = q.isNotEmpty || _filter != 0;
    final n = _groupCount(eligible.length);
    final shown = (_showAll || filtering) ? matches : matches.take(4).toList();
    var i = 0;

    String preview = '';
    if (n != null && n <= eligible.length) {
      final sizes = AppState.sizesFor(eligible.length, n);
      final lo = sizes.reduce(min);
      final hi = sizes.reduce(max);
      preview =
          '$n kelompok · ${lo == hi ? '$lo' : '$lo–$hi'} anggota per kelompok';
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Reveal(
              index: i++,
              child: const ScreenHeader(
                title: 'Cari Kelompok',
                subtitle: 'Bagi mahasiswa lewat roda atau spin otomatis.',
              ),
            ),
            const SizedBox(height: 18),
            if (course == null)
              const AppCard(
                child: EmptyState(
                  icon: Icons.menu_book_rounded,
                  title: 'Belum ada mata kuliah',
                  message: 'Tambahkan mata kuliah di Beranda dulu.',
                ),
              )
            else ...[
              Reveal(
                index: i++,
                child: PickerField(
                  label: 'Mata Kuliah',
                  hint: 'Pilih mata kuliah',
                  value: course.name,
                  onTap: () => _pickCourse(app, course),
                ),
              ),
              const SizedBox(height: 14),
              Reveal(
                index: i++,
                child: AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  radius: 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Mahasiswa yang ikut dibagi',
                          style: TextStyle(fontSize: 15.5, color: context.muted)),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          AnimatedCount(
                            value: eligible.length,
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: context.accent,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Text('mahasiswa',
                                style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: context.accent)),
                          ),
                        ],
                      ),
                      if (izin + sakit > 0)
                        Text('${students.length} terdaftar · $izin izin · $sakit sakit tidak ikut',
                            style: TextStyle(fontSize: 14, color: context.muted)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Reveal(
                index: i++,
                child: SegmentedToggle(
                  labels: const ['Jumlah kelompok', 'Anggota per kelompok'],
                  index: _mode,
                  onChanged: (m) => setState(() {
                    _mode = m;
                    _num.clear();
                  }),
                ),
              ),
              const SizedBox(height: 16),
              Reveal(
                index: i++,
                child: AppTextField(
                  label: _mode == 0 ? 'Jumlah kelompok' : 'Anggota per kelompok',
                  hint: _mode == 0 ? 'Contoh: 8' : 'Contoh: 4',
                  controller: _num,
                  keyboardType: TextInputType.number,
                  maxLength: 3,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topLeft,
                child: preview.isEmpty
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Pill(preview,
                              tone: Tone.green, icon: Icons.auto_awesome_rounded),
                        ),
                      ),
              ),
              const SizedBox(height: 20),
              Reveal(
                index: i++,
                child: const Text('Data Mahasiswa',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 4),
              Text('Status izin/sakit tersimpan untuk hari ini dan tidak ikut dibagi. Rekap lengkap ada di Data Mahasiswa pada detail mata kuliah.',
                  style: TextStyle(fontSize: 14.5, height: 1.35, color: context.muted)),
              const SizedBox(height: 12),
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
                      (0, 'Semua (${students.length})'),
                      (1, 'Hadir (${eligible.length})'),
                      (2, 'Izin ($izin)'),
                      (3, 'Sakit ($sakit)'),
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
              const SizedBox(height: 12),
              if (matches.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                      students.isEmpty
                          ? 'Belum ada mahasiswa di mata kuliah ini.'
                          : 'Tidak ada mahasiswa yang cocok.',
                      style: TextStyle(fontSize: 15.5, color: context.muted)),
                ),
              AnimatedSize(
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    for (final s in shown)
                      StudentPresenceCard(
                        student: s,
                        presence: pres(s),
                        totals: app.attendanceTotals(course.id, s.nim),
                        onPresence: (p) => _setStatus(app, course, s, p),
                      ),
                  ],
                ),
              ),
              if (!filtering && matches.length > 4)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Pressable(
                    onTap: () => setState(() => _showAll = !_showAll),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        _showAll
                            ? 'Sembunyikan'
                            : 'Lihat semua (${matches.length})',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, color: context.accent),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Reveal(
                index: i++,
                child: PrimaryButton(
                  label: 'Mulai Gacha (Roda)',
                  icon: Icons.casino_rounded,
                  onPressed: () => _start(course, eligible),
                ),
              ),
              const SizedBox(height: 12),
              Reveal(
                index: i++,
                child: PrimaryButton(
                  label: 'Spin Otomatis (Tanpa Roda)',
                  icon: Icons.touch_app_rounded,
                  outlined: true,
                  onPressed: () => _startManual(course, eligible),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
