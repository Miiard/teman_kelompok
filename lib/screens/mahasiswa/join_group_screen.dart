import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/ui.dart';
import 'group_detail_screen.dart';

/// Tab "Join": mahasiswa memasukkan PIN dosen lalu memilih kelompok.
class JoinGroupScreen extends StatefulWidget {
  const JoinGroupScreen({super.key});

  @override
  State<JoinGroupScreen> createState() => _JoinGroupScreenState();
}

class _JoinGroupScreenState extends State<JoinGroupScreen>
    with SingleTickerProviderStateMixin {
  final _pin = TextEditingController();
  String? _error;
  bool _checking = false;

  late final AnimationController _shake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 460));

  @override
  void dispose() {
    _pin.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _fail(String msg) {
    HapticFeedback.heavyImpact();
    setState(() => _error = msg);
    _shake.forward(from: 0);
  }

  Future<void> _verify(AppState app) async {
    FocusScope.of(context).unfocus();
    final pin = _pin.text.trim();
    if (pin.length != 6) return _fail('PIN terdiri dari 6 digit.');
    setState(() {
      _error = null;
      _checking = true;
    });
    final err = await app.verifyPin(pin);
    if (!mounted) return;
    setState(() => _checking = false);
    if (err != null) return _fail(err);
    HapticFeedback.mediumImpact();
    showToast(context, 'PIN terverifikasi');
  }

  Future<void> _join(AppState app, int i) async {
    final s = app.session!;
    if (!app.sessionActive) {
      showToast(context, 'Waktu pemilihan sudah berakhir', error: true);
      return;
    }
    if (s.myGroup == i) return;
    if (s.groups[i].count >= s.groups[i].capacity) {
      HapticFeedback.heavyImpact();
      showToast(context, '${s.groups[i].name} sudah penuh', error: true);
      return;
    }
    final err = await app.joinGroup(i);
    if (!mounted) return;
    if (err != null) {
      showToast(context, err, error: true);
    } else {
      HapticFeedback.mediumImpact();
      showToast(context, 'Kamu masuk ${s.groups[i].name}',
          icon: Icons.celebration_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.session;
    final unlocked = app.pinVerified && s != null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
          children: [
            const Reveal(
              index: 0,
              child: Text('Join Kelompok',
                  style: TextStyle(
                      fontSize: 32, fontWeight: FontWeight.w800, height: 1.15)),
            ),
            const SizedBox(height: 6),
            Reveal(
              index: 1,
              child: Text('Masukkan PIN dari dosen.',
                  style: TextStyle(fontSize: 17, color: context.muted)),
            ),
            const SizedBox(height: 16),
            Reveal(
              index: 2,
              child: AnimatedBuilder(
                animation: _shake,
                builder: (context, child) {
                  final t = _shake.value;
                  final dx = math.sin(t * math.pi * 5) * 11 * (1 - t);
                  return Transform.translate(offset: Offset(dx, 0), child: child);
                },
                child: AppTextField(
                  label: 'PIN',
                  hint: 'Masukkan PIN',
                  controller: _pin,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  letterSpacing: 6,
                  prefixIcon: Icons.lock_outline_rounded,
                  errorText: _error,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.done,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  onSubmitted: (_) => _verify(app),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: 3,
              child: PrimaryButton(
                label: unlocked ? 'PIN Terverifikasi' : 'Verifikasi PIN',
                icon: unlocked ? Icons.verified_rounded : null,
                outlined: true,
                loading: _checking,
                onPressed: () => _verify(app),
              ),
            ),
            const SizedBox(height: 22),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.04),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: unlocked
                  ? _Groups(key: const ValueKey('open'), onJoin: (i) => _join(app, i))
                  : const _Locked(key: ValueKey('locked')),
            ),
          ],
        ),
      ),
    );
  }
}

class _Locked extends StatelessWidget {
  const _Locked({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final has = app.session != null;
    return Reveal(
      index: 4,
      child: AppCard(
        child: EmptyState(
          icon: Icons.lock_rounded,
          title: 'Kelompok masih terkunci',
          message: has
              ? 'Masukkan PIN 6 digit dari dosen, lalu ketuk "Verifikasi PIN" untuk melihat kelompok yang tersedia.'
              : 'Belum ada sesi join yang dibuka. Kamu akan dapat notifikasi saat dosen membukanya.',
        ),
      ),
    );
  }
}

class _Groups extends StatelessWidget {
  const _Groups({super.key, required this.onJoin});
  final ValueChanged<int> onJoin;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.session!;
    final course = app.courseOrNull(s.courseId);
    if (course == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Kelompok Tersedia',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
            ),
            ValueListenableBuilder<DateTime>(
              valueListenable: app.tick,
              builder: (context, now, _) {
                final left = s.endsAt.difference(now);
                final over = left.isNegative || left.inSeconds == 0;
                final urgent = !over && left.inMinutes < 5;
                return AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 300),
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: over || urgent ? AppColors.danger : context.muted,
                  ),
                  child: Text(over
                      ? 'Waktu habis'
                      : 'Sisa waktu: [${fmtCountdown(left)}]'),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: Pill(course.name, fontSize: 14),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < s.groups.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Reveal(
              index: i,
              child: _GroupTile(
                info: s.groups[i],
                joined: s.myGroup == i,
                onTap: () => onJoin(i),
              ),
            ),
          ),
        if (s.myGroup != null) ...[
          const SizedBox(height: 4),
          Reveal(
            index: s.groups.length,
            child: AppCard(
              color: context.softIndigo,
              child: Row(
                children: [
                  Icon(Icons.celebration_rounded, color: context.accent, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Kamu di ${s.groups[s.myGroup!].name}',
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800)),
                        Text('Bisa pindah sampai ${fmtTime(s.endsAt)}.',
                            style: TextStyle(fontSize: 14.5, color: context.muted)),
                      ],
                    ),
                  ),
                  Pressable(
                    onTap: () {
                      final g = s.groups[s.myGroup!];
                      pushFull<void>(
                        context,
                        GroupDetailScreen(
                          courseId: s.courseId,
                          groupName: g.name,
                          memberCount: g.count,
                          fromSession: true,
                          gacha: false,
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text('Buka',
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile(
      {required this.info, required this.joined, required this.onTap});
  final JoinGroupInfo info;
  final bool joined;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final full = info.count >= info.capacity && !joined;
    final ratio = info.capacity == 0 ? 0.0 : info.count / info.capacity;
    final barColor = joined
        ? AppColors.green
        : full
            ? AppColors.danger
            : ratio >= 0.8
                ? const Color(0xFFF59E0B)
                : AppColors.primary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: joined
              ? AppColors.green
              : (context.isDark ? context.border.withOpacity(0.55) : Colors.transparent),
          width: joined ? 2 : 1,
        ),
        boxShadow: softShadow(context),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(info.name,
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Row(
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (c, a) => ScaleTransition(
                          scale: a, child: FadeTransition(opacity: a, child: c)),
                      child: Text('${info.count}',
                          key: ValueKey(info.count),
                          style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: context.ink)),
                    ),
                    Text('/${info.capacity} anggota',
                        style: TextStyle(fontSize: 15.5, color: context.muted)),
                  ],
                ),
                const SizedBox(height: 10),
                ProgressBar(value: ratio, color: barColor, height: 7),
              ],
            ),
          ),
          const SizedBox(width: 16),
          _JoinButton(joined: joined, full: full, onTap: onTap),
        ],
      ),
    );
  }
}

class _JoinButton extends StatelessWidget {
  const _JoinButton(
      {required this.joined, required this.full, required this.onTap});
  final bool joined;
  final bool full;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String label = joined ? 'Terpilih' : (full ? 'Penuh' : 'Gabung');
    final bool filled = !full && !joined;
    final Color fg = joined
        ? Colors.white
        : full
            ? context.accent
            : Colors.white;

    return Pressable(
      onTap: joined
          ? null
          : () {
              HapticFeedback.lightImpact();
              onTap();
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minWidth: 92),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: BoxDecoration(
          color: joined
              ? AppColors.green
              : filled
                  ? AppColors.primary
                  : context.card,
          borderRadius: BorderRadius.circular(18),
          border: full ? Border.all(color: AppColors.primary, width: 2) : null,
          boxShadow: filled
              ? [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (joined) ...[
              const Icon(Icons.check_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 4),
            ],
            Text(label,
                style: TextStyle(
                    color: fg, fontWeight: FontWeight.w800, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}
