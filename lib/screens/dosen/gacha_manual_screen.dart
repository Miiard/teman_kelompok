import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui.dart';
import 'gacha_result_screen.dart';

/// Spin otomatis: tanpa roda berputar. Tiap ketukan langsung membentuk satu kelompok
/// secara acak. Setelah semua kelompok terbentuk, hasil disimpan lewat tombol Simpan
/// dan otomatis muncul di histori dosen maupun mahasiswa.
class GachaManualScreen extends StatefulWidget {
  const GachaManualScreen({
    super.key,
    required this.course,
    required this.groupCount,
    required this.pool,
  });
  final Course course;
  final int groupCount;
  final List<Student> pool;

  @override
  State<GachaManualScreen> createState() => _GachaManualScreenState();
}

class _GachaManualScreenState extends State<GachaManualScreen> {
  final _rnd = Random();
  late List<Student> _remaining = [...widget.pool];
  late final List<int> _sizes =
      AppState.sizesFor(widget.pool.length, widget.groupCount);
  final List<DrawGroup> _groups = [];
  bool _saving = false;
  bool _saved = false;
  GachaEntry? _entry;

  bool get _done => _groups.length == widget.groupCount;

  void _spin() {
    if (_done || _saved) return;
    _remaining.shuffle(_rnd);
    final size = _sizes[_groups.length];
    final members = _remaining.take(size).toList();
    _remaining = _remaining.skip(size).toList();
    HapticFeedback.mediumImpact();
    setState(() {
      _groups.add(DrawGroup('Kelompok ${_groups.length + 1}', members));
    });
  }

  void _reset() {
    HapticFeedback.lightImpact();
    setState(() {
      _groups.clear();
      _remaining = [...widget.pool];
    });
  }

  GachaEntry _ensureEntry() {
    return _entry ??= GachaEntry(
      courseId: widget.course.id,
      courseName: widget.course.name,
      date: AppScope.of(context).now,
      groups: _groups,
    );
  }

  Future<void> _save() async {
    if (_saved || _saving || !_done) return;
    setState(() => _saving = true);
    final err = await AppScope.of(context).addGachaEntry(_ensureEntry());
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      showToast(context, err, error: true);
      return;
    }
    setState(() => _saved = true);
    showToast(context, 'Hasil disimpan ke histori dosen dan mahasiswa');
  }

  @override
  Widget build(BuildContext context) {
    final next = _groups.length;
    final nextSize = _done ? 0 : _sizes[next];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          children: [
            Reveal(
              child: ScreenHeader(
                title: 'Spin Otomatis',
                subtitle: widget.course.name,
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: 1,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _done
                          ? 'Semua kelompok sudah terbentuk'
                          : 'Kelompok ${next + 1} dari ${widget.groupCount}',
                      style: const TextStyle(
                          fontSize: 21, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _done
                          ? 'Simpan hasilnya agar tampil di histori.'
                          : '$nextSize anggota akan dipilih acak. Sisa ${_remaining.length} mahasiswa.',
                      style: TextStyle(fontSize: 15.5, color: context.muted),
                    ),
                    const SizedBox(height: 12),
                    ProgressBar(value: _groups.length / widget.groupCount),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: _done ? 'Semua Terbentuk' : 'Spin Kelompok ${next + 1}',
                      icon: Icons.touch_app_rounded,
                      onPressed: (_done || _saved) ? null : _spin,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_groups.isEmpty)
              AppCard(
                child: Text('Ketuk tombol spin untuk membentuk Kelompok 1.',
                    style: TextStyle(fontSize: 16, color: context.muted)),
              ),
            for (var g = _groups.length - 1; g >= 0; g--)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _GroupCard(key: ValueKey(_groups[g].name), group: _groups[g]),
              ),
            const SizedBox(height: 4),
            PrimaryButton(
              label: _saved ? 'Tersimpan di Histori' : 'Simpan ke Histori',
              icon: _saved ? Icons.check_circle_rounded : Icons.bookmark_add_outlined,
              loading: _saving,
              onPressed: (_done && !_saved) ? _save : null,
            ),
            const SizedBox(height: 12),
            if (_saved)
              PrimaryButton(
                label: 'Lihat Hasil & Tukar Anggota',
                icon: Icons.emoji_events_rounded,
                outlined: true,
                onPressed: () => pushFull<void>(
                    context, GachaResultScreen(entry: _ensureEntry())),
              )
            else if (_groups.isNotEmpty)
              PrimaryButton(
                label: 'Ulang dari Awal',
                icon: Icons.refresh_rounded,
                outlined: true,
                onPressed: _reset,
              ),
          ],
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({super.key, required this.group});
  final DrawGroup group;

  @override
  Widget build(BuildContext context) {
    final t = toneOf(context, Tone.indigo);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
      ),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(group.name,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800)),
                ),
                Pill('${group.members.length} anggota', tone: Tone.green),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in group.members)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: t.bg,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(m.name,
                        style: TextStyle(
                            color: t.fg,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
