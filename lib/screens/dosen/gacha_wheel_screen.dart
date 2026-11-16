import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui.dart';
import 'gacha_result_screen.dart';

class GachaWheelScreen extends StatefulWidget {
  const GachaWheelScreen({
    super.key,
    required this.course,
    required this.groupCount,
    required this.pool,
  });
  final Course course;
  final int groupCount;
  final List<Student> pool;

  @override
  State<GachaWheelScreen> createState() => _GachaWheelScreenState();
}

class _GachaWheelScreenState extends State<GachaWheelScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4600),
  );
  final _rnd = Random();
  late final List<Student> _remaining = [...widget.pool]..shuffle(_rnd);
  late final List<int> _sizes =
      AppState.sizesFor(widget.pool.length, widget.groupCount);
  final List<DrawGroup> _groups = [];
  late List<Student> _slices;
  Animation<double>? _anim;
  double _rot = 0;
  int _winner = 0;
  int _lastTick = -1;
  bool _spinning = false;
  bool _saved = false;
  GachaEntry? _entry;

  bool get _done => _groups.length == widget.groupCount;

  @override
  void initState() {
    super.initState();
    _slices = _sample();
    _c.addListener(_onTick);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  List<Student> _sample() {
    final l = [..._remaining]..shuffle(_rnd);
    return l.take(8).toList();
  }

  void _onTick() {
    if (!_spinning || _anim == null) return;
    final n = _slices.length;
    final s = 2 * pi / n;
    final idx = (((-_anim!.value) % (2 * pi)) / s).floor();
    if (idx != _lastTick) {
      _lastTick = idx;
      HapticFeedback.selectionClick();
    }
  }

  void _spin() {
    if (_spinning || _done) return;
    final n = _slices.length;
    final s = 2 * pi / n;
    _winner = _rnd.nextInt(n);
    final jitter = (_rnd.nextDouble() - 0.5) * s * 0.6;
    final targetMod = -((_winner + 0.5) * s + jitter);
    final delta = (targetMod - _rot) % (2 * pi);
    final end = _rot + 5 * 2 * pi + delta;
    _anim = Tween<double>(begin: _rot, end: end)
        .animate(CurvedAnimation(parent: _c, curve: Curves.easeOutQuart));
    HapticFeedback.mediumImpact();
    setState(() => _spinning = true);
    _c.forward(from: 0).whenComplete(_onStop);
  }

  void _onStop() {
    if (!mounted) return;
    _rot = _anim!.value % (2 * pi);
    final winner = _slices[_winner];
    final size = _sizes[_groups.length];
    final rest = _remaining.where((s) => s.nim != winner.nim).toList()
      ..shuffle(_rnd);
    final members = <Student>[winner, ...rest.take(size - 1)];
    _remaining.removeWhere((s) => members.any((m) => m.nim == s.nim));
    _groups.add(DrawGroup('Kelompok ${_groups.length + 1}', members));
    HapticFeedback.heavyImpact();
    setState(() {
      _spinning = false;
      if (_remaining.isNotEmpty) _slices = _sample();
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
    if (_saved) return;
    final app = AppScope.of(context);
    final err = await app.addGachaEntry(_ensureEntry());
    if (!mounted) return;
    if (err != null) {
      showToast(context, err, error: true);
      return;
    }
    setState(() => _saved = true);
    showToast(context, 'Hasil gacha disimpan ke histori');
  }

  @override
  Widget build(BuildContext context) {
    final latest = _groups.isEmpty ? null : _groups.last;
    final remainingCount = _remaining.length;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          children: [
            Reveal(
              child: ScreenHeader(
                title: 'Gacha Kelompok',
                subtitle: widget.course.name,
                onBack: _spinning ? null : () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(height: 10),
            Reveal(
              index: 1,
              child: GestureDetector(
                onTap: _spin,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (_, __) => CustomPaint(
                      painter: _WheelPainter(
                        rot: _spinning ? _anim!.value : _rot,
                        names: [for (final s in _slices) s.name.split(' ').first],
                        dark: context.isDark,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                _done
                    ? 'Semua kelompok sudah terbentuk 🎉'
                    : 'Ketuk roda atau tombol untuk memutar',
                style: TextStyle(fontSize: 15.5, color: context.muted),
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: _spinning
                  ? 'Memutar...'
                  : _done
                      ? 'Lihat Hasil Gacha'
                      : 'Putar Roda',
              icon: _done ? Icons.emoji_events_rounded : Icons.casino_rounded,
              onPressed: _spinning
                  ? null
                  : _done
                      ? () => pushFull<void>(
                          context, GachaResultScreen(entry: _ensureEntry()))
                      : _spin,
            ),
            const SizedBox(height: 14),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 450),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(scale: anim, child: child),
              ),
              child: latest == null
                  ? AppCard(
                      key: const ValueKey('empty'),
                      child: Text(
                        'Putar roda untuk membentuk Kelompok 1.',
                        style: TextStyle(fontSize: 16, color: context.muted),
                      ),
                    )
                  : AppCard(
                      key: ValueKey(latest.name),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(latest.name,
                                    style: const TextStyle(
                                        fontSize: 21, fontWeight: FontWeight.w800)),
                              ),
                              Pill('${latest.members.length} anggota',
                                  tone: Tone.green),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var m = 0; m < latest.members.length; m++)
                                _NameChip(
                                  name: latest.members[m].name,
                                  delay: m * 90,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(16),
              radius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_groups.length} dari ${widget.groupCount} kelompok',
                          style: const TextStyle(
                              fontSize: 15.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text('sisa $remainingCount mahasiswa',
                          style: TextStyle(fontSize: 14.5, color: context.muted)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ProgressBar(value: _groups.length / widget.groupCount),
                ],
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: _saved ? 'Tersimpan di Histori' : 'Simpan ke Histori',
              icon: _saved ? Icons.check_circle_rounded : Icons.bookmark_add_outlined,
              outlined: true,
              onPressed: (_done && !_saved) ? _save : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _NameChip extends StatelessWidget {
  const _NameChip({required this.name, required this.delay});
  final String name;
  final int delay;

  @override
  Widget build(BuildContext context) {
    final t = toneOf(context, Tone.indigo);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + delay),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Transform.scale(
        scale: v.clamp(0.0, 1.2).toDouble(),
        child: Opacity(opacity: v.clamp(0.0, 1.0).toDouble(), child: child),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: t.bg,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(name,
            style: TextStyle(
                color: t.fg, fontWeight: FontWeight.w700, fontSize: 14.5)),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({required this.rot, required this.names, required this.dark});
  final double rot;
  final List<String> names;
  final bool dark;

  static const _colors = [
    Color(0xFFF8DC74),
    Color(0xFF88E1A8),
    Color(0xFF6BB4E8),
    Color(0xFFB58AD1),
  ];
  static const _hub = 34.0;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = min(size.width, size.height) / 2 - 28;
    final n = names.length;
    if (n == 0) return;
    final s = 2 * pi / n;

    // bayangan
    canvas.drawCircle(
      c.translate(0, 8),
      r + 8,
      Paint()
        ..color = Colors.black.withOpacity(dark ? 0.45 : 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    final rect = Rect.fromCircle(center: c, radius: r);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = Colors.white;

    for (var i = 0; i < n; i++) {
      var color = _colors[i % 4];
      if (i == n - 1 && n > 1 && i % 4 == 0) color = _colors[2];
      final p = Paint()..color = color;
      if (n == 1) {
        canvas.drawCircle(c, r, p);
      } else {
        canvas.drawArc(rect, rot + i * s, s, true, p);
        canvas.drawArc(rect, rot + i * s, s, true, line);
      }
    }

    // cincin luar + lampu
    canvas.drawCircle(
      c,
      r + 5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = AppColors.primary,
    );
    for (var k = 0; k < 18; k++) {
      final a = k * 2 * pi / 18;
      canvas.drawCircle(
        c + Offset(cos(a), sin(a)) * (r + 5),
        2.6,
        Paint()..color = Colors.white.withOpacity(0.9),
      );
    }

    // nama
    for (var i = 0; i < n; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: names[i],
          style: const TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: r - _hub - 26);
      final a = rot + (i + 0.5) * s;
      final na = a % (2 * pi);
      final flip = na > pi / 2 && na < 3 * pi / 2;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(a);
      if (flip) {
        canvas.rotate(pi);
        tp.paint(canvas, Offset(-(r - 14), -tp.height / 2));
      } else {
        tp.paint(canvas, Offset(r - 14 - tp.width, -tp.height / 2));
      }
      canvas.restore();
    }

    // hub
    canvas.drawCircle(
      c.translate(0, 2),
      _hub,
      Paint()
        ..color = Colors.black.withOpacity(0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(c, _hub, Paint()..color = Colors.white);
    canvas.drawCircle(
      c,
      _hub - 9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = AppColors.primary.withOpacity(0.25),
    );

    // penunjuk di kanan
    final pointer = Path()
      ..moveTo(c.dx + r - 4, c.dy)
      ..lineTo(c.dx + r + 26, c.dy - 18)
      ..lineTo(c.dx + r + 26, c.dy + 18)
      ..close();
    canvas.drawShadow(pointer, Colors.black, 5, false);
    canvas.drawPath(pointer, Paint()..color = const Color(0xFF1FA060));
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) =>
      old.rot != rot || old.names != names || old.dark != dark;
}
