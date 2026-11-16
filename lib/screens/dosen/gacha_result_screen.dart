import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/pdf_export.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/avatar.dart';
import '../../widgets/ui.dart';

class GachaResultScreen extends StatefulWidget {
  const GachaResultScreen({super.key, required this.entry});
  final GachaEntry entry;

  @override
  State<GachaResultScreen> createState() => _GachaResultScreenState();
}

class _GachaResultScreenState extends State<GachaResultScreen> {
  int? _selG;
  int? _selM;
  int _gen = 0;
  bool _exporting = false;

  List<DrawGroup> get _groups => widget.entry.groups!;
  bool get _locked => widget.entry.locked;

  void _lockedToast() => showToast(
      context, 'Hasil dikunci. Buka kunci dulu untuk mengubah susunan.',
      error: true, icon: Icons.lock_rounded);

  /// Ketua yang sudah tidak ada di kelompoknya dilepas (server melakukan hal yang sama).
  void _fixLeaders() {
    for (var g = 0; g < _groups.length; g++) {
      final m = widget.entry.meta[g];
      if (m?.leaderNim != null &&
          !_groups[g].members.any((s) => s.nim == m!.leaderNim)) {
        m!.leaderNim = null;
      }
    }
  }

  Future<void> _toggleLock() async {
    final app = AppScope.of(context);
    final err = await app.setDrawLocked(widget.entry, !_locked);
    if (!mounted) return;
    if (err != null) {
      showToast(context, err, error: true);
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _selG = null;
      _selM = null;
    });
    showToast(context, _locked ? 'Hasil dikunci' : 'Kunci dibuka',
        icon: _locked ? Icons.lock_rounded : Icons.lock_open_rounded);
  }

  Future<void> _rename(int g) async {
    if (widget.entry.id == null) {
      showToast(context, 'Simpan hasil ke histori dulu', error: true);
      return;
    }
    final name = await showInputSheet(
      context,
      title: 'Nama kelompok',
      subtitle: 'Nama ini tampil di aplikasi mahasiswa. Maksimal 40 karakter.',
      label: 'Nama kelompok',
      hint: 'Contoh: Tim Garuda',
      button: 'Simpan Nama',
      initial: widget.entry.meta[g]?.title ?? '',
    );
    if (name == null || !mounted) return;
    final err = await AppScope.of(context)
        .setGroupMeta(widget.entry, g, title: name);
    if (!mounted) return;
    if (err != null) {
      showToast(context, err, error: true);
    } else {
      setState(() {});
    }
  }

  Future<void> _setLeader(int g, Student s, bool isLeaderNow) async {
    if (widget.entry.id == null) {
      showToast(context, 'Simpan hasil ke histori dulu', error: true);
      return;
    }
    if (isLeaderNow) return;
    HapticFeedback.selectionClick();
    final err = await AppScope.of(context)
        .setGroupMeta(widget.entry, g, leaderNim: s.nim);
    if (!mounted) return;
    if (err != null) {
      showToast(context, err, error: true);
    } else {
      setState(() {});
      showToast(context, '${s.name.split(' ').first} jadi ketua',
          icon: Icons.star_rounded);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus hasil pembagian?',
      message:
          'Hasil ini dihapus dari histori dosen dan mahasiswa. Tindakan ini tidak bisa dibatalkan.',
      confirmLabel: 'Hapus',
      danger: true,
    );
    if (!ok || !mounted) return;
    final err = await AppScope.of(context).deleteDraw(widget.entry.id!);
    if (!mounted) return;
    if (err != null) {
      showToast(context, err, error: true);
      return;
    }
    showToast(context, 'Hasil dihapus');
    Navigator.of(context).maybePop();
  }

  void _tap(int g, int m) {
    if (_locked) {
      _lockedToast();
      return;
    }
    HapticFeedback.selectionClick();
    if (_selG == null) {
      setState(() {
        _selG = g;
        _selM = m;
      });
      return;
    }
    if (_selG == g && _selM == m) {
      setState(() {
        _selG = null;
        _selM = null;
      });
      return;
    }
    final a = _groups[_selG!].members;
    final b = _groups[g].members;
    final name1 = a[_selM!].name.split(' ').first;
    final name2 = b[m].name.split(' ').first;
    final tmp = a[_selM!];
    a[_selM!] = b[m];
    b[m] = tmp;
    HapticFeedback.mediumImpact();
    _fixLeaders();
    AppScope.of(context).updateGacha(widget.entry);
    setState(() {
      _selG = null;
      _selM = null;
    });
    showToast(context, '$name1 ⇄ $name2 ditukar', icon: Icons.swap_horiz_rounded);
  }

  void _reshuffle() {
    if (_locked) {
      _lockedToast();
      return;
    }
    final all = [for (final g in _groups) ...g.members];
    final fresh = AppState.buildDraw(all, _groups.length);
    for (var i = 0; i < _groups.length; i++) {
      _groups[i].members = fresh[i].members;
    }
    HapticFeedback.heavyImpact();
    _fixLeaders();
    AppScope.of(context).updateGacha(widget.entry);
    setState(() {
      _gen++;
      _selG = null;
      _selM = null;
    });
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      await exportGroupsPdf(
        course: widget.entry.courseName,
        date: widget.entry.date,
        groups: [
          for (var g = 0; g < _groups.length; g++)
            DrawGroup(widget.entry.titleOf(g), _groups[g].members),
        ],
      );
    } catch (e) {
      if (mounted) showToast(context, 'Gagal membuat PDF: $e', error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _groups.fold<int>(0, (a, g) => a + g.members.length);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
              child: Reveal(
                child: ScreenHeader(
                  title: 'Hasil Gacha',
                  subtitle:
                      '${_groups.length} kelompok · $total mahasiswa · ${fmtDate(widget.entry.date)}',
                  onBack: () => Navigator.of(context).maybePop(),
                  trailing: widget.entry.id == null
                      ? null
                      : RoundIconButton(
                          icon: _locked
                              ? Icons.lock_rounded
                              : Icons.lock_open_rounded,
                          onTap: _toggleLock,
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _locked
                    ? const Pill('Dikunci · susunan tidak bisa diubah',
                        tone: Tone.gray, icon: Icons.lock_rounded)
                    : Text(
                        'Ketuk nama untuk menukar anggota. Ketuk bintang untuk memilih ketua.',
                        style: TextStyle(fontSize: 15.5, color: context.muted)),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                            begin: const Offset(0, 0.04), end: Offset.zero)
                        .animate(anim),
                    child: child,
                  ),
                ),
                child: ListView.builder(
                  key: ValueKey(_gen),
                  padding: const EdgeInsets.fromLTRB(22, 4, 22, 12),
                  itemCount: _groups.length,
                  itemBuilder: (context, g) {
                    final grp = _groups[g];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Reveal(
                        index: g,
                        dy: 0.12,
                        child: AppCard(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Pressable(
                                      onTap: () => _rename(g),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                              child: Pill(
                                                  widget.entry.titleOf(g))),
                                          const SizedBox(width: 6),
                                          Icon(Icons.edit_rounded,
                                              size: 16, color: context.muted),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Spacer(),
                                  Text('${grp.members.length} anggota',
                                      style: TextStyle(
                                          fontSize: 14, color: context.muted)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              for (var m = 0; m < grp.members.length; m++)
                                _MemberTile(
                                  student: grp.members[m],
                                  selected: _selG == g && _selM == m,
                                  leader: (widget.entry.leaderOf(g) ??
                                          grp.members.first.nim) ==
                                      grp.members[m].nim,
                                  onTap: () => _tap(g, m),
                                  onLeader: () => _setLeader(
                                      g,
                                      grp.members[m],
                                      (widget.entry.leaderOf(g) ??
                                              grp.members.first.nim) ==
                                          grp.members[m].nim),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          label: 'Acak Ulang',
                          icon: _locked
                              ? Icons.lock_rounded
                              : Icons.shuffle_rounded,
                          outlined: true,
                          onPressed: _locked ? null : _reshuffle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PrimaryButton(
                          label: 'Ekspor PDF',
                          icon: Icons.picture_as_pdf_rounded,
                          loading: _exporting,
                          onPressed: _export,
                        ),
                      ),
                    ],
                  ),
                  if (widget.entry.id != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: TextButton.icon(
                        onPressed: _delete,
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: AppColors.danger, size: 20),
                        label: const Text('Hapus hasil ini',
                            style: TextStyle(
                                color: AppColors.danger,
                                fontWeight: FontWeight.w800)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.student,
    required this.selected,
    required this.leader,
    required this.onTap,
    required this.onLeader,
  });
  final Student student;
  final bool selected;
  final bool leader;
  final VoidCallback onTap;
  final VoidCallback onLeader;

  @override
  Widget build(BuildContext context) {
    final t = toneOf(context, Tone.indigo);
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? context.softIndigo : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.transparent,
            width: 1.8,
          ),
        ),
        child: Row(
          children: [
            if (student.avatar != null)
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: selected ? AppColors.primary : Colors.transparent,
                      width: 2.5),
                ),
                child: UserAvatar(
                    name: student.name, path: student.avatar, size: 46),
              )
            else
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : t.bg,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  initialOf(student.name),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : t.fg,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(student.name,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  Text('NIM ${student.nim}',
                      style: TextStyle(fontSize: 14.5, color: context.muted)),
                ],
              ),
            ),
            AnimatedOpacity(
              opacity: selected ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: const Icon(Icons.swap_horiz_rounded,
                  color: AppColors.primary),
            ),
            IconButton(
              tooltip: leader ? 'Ketua kelompok' : 'Jadikan ketua',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                leader ? Icons.star_rounded : Icons.star_outline_rounded,
                color: leader ? const Color(0xFFF5B301) : context.muted,
              ),
              onPressed: onLeader,
            ),
          ],
        ),
      ),
    );
  }
}
