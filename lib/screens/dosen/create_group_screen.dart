import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/ui.dart';

class DosenCreateGroupScreen extends StatefulWidget {
  const DosenCreateGroupScreen({super.key});

  @override
  State<DosenCreateGroupScreen> createState() => _DosenCreateGroupScreenState();
}

class _DosenCreateGroupScreenState extends State<DosenCreateGroupScreen> {
  String? _courseId;
  final _count = TextEditingController();
  final _cap = TextEditingController();
  DateTime? _endsAt;
  String? _pin;
  bool _loading = false;

  @override
  void dispose() {
    _count.dispose();
    _cap.dispose();
    super.dispose();
  }

  Course? _course(AppState app) {
    final list = app.dosenCourses;
    if (list.isEmpty) return null;
    return list.firstWhere((c) => c.id == _courseId, orElse: () => list.first);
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
    if (id != null) setState(() => _courseId = id);
  }

  Future<void> _pickTime(AppState app) async {
    final d = await pickDateTime(
        context, _endsAt ?? app.now.add(const Duration(hours: 2)), app.now);
    if (d != null) setState(() => _endsAt = d);
  }

  Future<void> _create(AppState app, Course? course) async {
    FocusScope.of(context).unfocus();
    final n = int.tryParse(_count.text.trim());
    final cap = int.tryParse(_cap.text.trim());
    if (course == null) {
      showToast(context, 'Tambahkan mata kuliah di Beranda dulu', error: true);
      return;
    }
    if (n == null || n <= 0) {
      showToast(context, 'Isi jumlah kelompok', error: true);
      return;
    }
    if (cap == null || cap <= 0) {
      showToast(context, 'Isi kapasitas maksimal per kelompok', error: true);
      return;
    }
    if (_endsAt == null) {
      showToast(context, 'Pilih batas waktu pemilihan', error: true);
      return;
    }
    if (!_endsAt!.isAfter(app.now)) {
      showToast(context, 'Batas waktu harus setelah sekarang', error: true);
      return;
    }
    setState(() => _loading = true);
    final res = await app.createSession(
      course: course,
      groupCount: n,
      capacity: cap,
      endsAt: _endsAt!,
    );
    if (!mounted) return;
    if (res.error != null) {
      setState(() => _loading = false);
      showToast(context, res.error!, error: true);
      return;
    }
    HapticFeedback.heavyImpact();
    setState(() {
      _pin = res.pin;
      _loading = false;
    });
    showToast(context, 'Sesi dibuat. Bagikan PIN ke mahasiswa');
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final course = _course(app);
    var i = 0;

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
                title: 'Buat Kelompok',
                subtitle: 'Mahasiswa memilih sendiri kelompoknya.',
              ),
            ),
            const SizedBox(height: 18),
            Reveal(
              index: i++,
              child: PickerField(
                label: 'Mata Kuliah',
                hint: 'Pilih mata kuliah',
                value: course?.name,
                onTap: () => course == null
                    ? showToast(context, 'Belum ada mata kuliah', error: true)
                    : _pickCourse(app, course),
              ),
            ),
            const SizedBox(height: 16),
            Reveal(
              index: i++,
              child: AppTextField(
                label: 'Jumlah Kelompok',
                hint: 'Contoh: 6',
                controller: _count,
                keyboardType: TextInputType.number,
                maxLength: 2,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ),
            const SizedBox(height: 16),
            Reveal(
              index: i++,
              child: AppTextField(
                label: 'Kapasitas Maksimal per Kelompok',
                hint: 'Contoh: 5',
                controller: _cap,
                keyboardType: TextInputType.number,
                maxLength: 2,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ),
            const SizedBox(height: 16),
            Reveal(
              index: i++,
              child: PickerField(
                label: 'Batas Waktu Pemilihan',
                hint: 'Pilih tanggal & jam',
                value: _endsAt == null ? null : fmtDateTime(_endsAt!),
                icon: Icons.calendar_month_rounded,
                onTap: () => _pickTime(app),
              ),
            ),
            const SizedBox(height: 16),
            Reveal(
              index: i++,
              child: _PinCard(pin: _pin),
            ),
            const SizedBox(height: 16),
            Reveal(
              index: i++,
              child: PrimaryButton(
                label: _pin == null ? 'Buat Kelompok & PIN' : 'Buat Sesi Baru',
                icon: Icons.group_add_rounded,
                loading: _loading,
                onPressed: () => _create(app, course),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinCard extends StatelessWidget {
  const _PinCard({required this.pin});
  final String? pin;

  @override
  Widget build(BuildContext context) {
    final has = pin != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('PIN sesi pembentukan kelompok',
                    style: TextStyle(fontSize: 16, color: context.muted)),
              ),
              if (has)
                Pressable(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: pin!));
                    showToast(context, 'PIN disalin');
                  },
                  child: Icon(Icons.copy_rounded, color: context.accent),
                ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: !has
                ? FittedBox(
                    key: const ValueKey('placeholder'),
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text('[PIN 6 DIGIT]',
                        style: TextStyle(
                          fontSize: 34,
                          letterSpacing: 6,
                          fontWeight: FontWeight.w800,
                          color: context.accent.withOpacity(0.45),
                        )),
                  )
                : Row(
                    key: ValueKey(pin),
                    children: [
                      for (var d = 0; d < pin!.length; d++)
                        _Digit(char: pin![d], delay: d * 110),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          Text(
            has
                ? 'Bagikan PIN ini ke mahasiswa. PIN berlaku sampai batas waktu pemilihan.'
                : 'Muncul setelah kelompok dibuat. Bagikan ke mahasiswa.',
            style: TextStyle(fontSize: 15, color: context.muted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _Digit extends StatelessWidget {
  const _Digit({required this.char, required this.delay});
  final String char;
  final int delay;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: Duration(milliseconds: 450 + delay),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Transform.translate(
          offset: Offset(0, (1 - v) * 18),
          child: Opacity(opacity: v.clamp(0.0, 1.0).toDouble(), child: child),
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: context.softIndigo,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            char,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: context.accent,
            ),
          ),
        ),
      ),
    );
  }
}
