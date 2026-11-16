import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';

const List<String> kNamaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
];
const List<String> kBulanPendek = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];
const List<String> kNamaHari = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'
];

// ------------------------------------------------------------------ fase waktu
enum SkyPhase { pagi, siang, sore, malam }

/// Pagi 05.00-10.59, siang 11.00-14.59, sore 15.00-18.29, malam 18.30-04.59.
SkyPhase phaseOfMinutes(double m) {
  if (m >= 300 && m < 660) return SkyPhase.pagi;
  if (m >= 660 && m < 900) return SkyPhase.siang;
  if (m >= 900 && m < 1110) return SkyPhase.sore;
  return SkyPhase.malam;
}

double minutesOf(DateTime d) => d.hour * 60 + d.minute + d.second / 60.0;

class PhaseMeta {
  const PhaseMeta(this.emoji, this.badge, this.greeting, this.subtitle);
  final String emoji;
  final String badge;
  final String greeting;
  final String subtitle;
}

const Map<SkyPhase, PhaseMeta> kPhaseMeta = {
  SkyPhase.pagi: PhaseMeta('🌅', 'Pagi • Burung Berkicau', 'Selamat Pagi',
      'Kawanan burung berkicau menyambut cerahnya pagi'),
  SkyPhase.siang: PhaseMeta('☀️', 'Siang • Pesawat Melintas', 'Selamat Siang',
      'Pesawat melintas di bawah langit siang yang cerah'),
  SkyPhase.sore: PhaseMeta('🌇', 'Sore • Layang-Layang', 'Selamat Sore',
      'Layang-layang menari indah di hangatnya langit senja'),
  SkyPhase.malam: PhaseMeta('🌙', 'Malam • Bintang Jatuh', 'Selamat Malam',
      'Bintang jatuh melintas tenang di langit malam berbintang'),
};

String zoneTag(DateTime d) {
  switch (d.timeZoneOffset.inHours) {
    case 7:
      return 'WIB';
    case 8:
      return 'WITA';
    case 9:
      return 'WIT';
    default:
      return d.timeZoneName;
  }
}

String two(int n) => n.toString().padLeft(2, '0');

// ------------------------------------------------------------------ util warna & gerak
double _lerp(double a, double b, double t) => a + (b - a) * t.clamp(0.0, 1.0);
Color _lc(int a, int b, double t) =>
    Color.lerp(Color(a), Color(b), t.clamp(0.0, 1.0))!;

/// Bobot (0..1) sebuah fase dengan transisi halus ±2 menit di batasnya.
double _phaseWeight(double m, double start, double end) {
  const f = 4.0;
  final inW = ((m - (start - f / 2)) / f).clamp(0.0, 1.0);
  final outW = (((end + f / 2) - m) / f).clamp(0.0, 1.0);
  return math.min(inW, outW);
}

double _nightWeight(double m) {
  final mm = m < 302 ? m + 1440 : m;
  return _phaseWeight(mm, 1110, 1740);
}

double _kf(List<double> xs, List<double> vs, double p) {
  for (var i = 0; i < xs.length - 1; i++) {
    if (p <= xs[i + 1]) {
      final t = (p - xs[i]) / (xs[i + 1] - xs[i]);
      return vs[i] + (vs[i + 1] - vs[i]) * t;
    }
  }
  return vs.last;
}

double _cyc(double t, double dur, double delay) {
  final x = t - delay;
  if (x < 0) return -1; // belum mulai
  return (x % dur) / dur;
}

// ------------------------------------------------------------------ latar langit
/// Langit hidup: gradasi 24 jam, matahari/bulan, awan, lalu animasi per fase waktu
/// (burung, pesawat, layang-layang, bintang jatuh).
class SkyBackground extends StatefulWidget {
  const SkyBackground({super.key, required this.tick, required this.minutesFor});
  final ValueListenable<DateTime> tick;

  /// Mengubah waktu nyata menjadi menit untuk langit (otomatis atau dikunci).
  final double Function(DateTime) minutesFor;

  @override
  State<SkyBackground> createState() => _SkyBackgroundState();
}

class _SkyBackgroundState extends State<SkyBackground>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) => _time.value = e.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DateTime>(
      valueListenable: widget.tick,
      builder: (_, now, __) => RepaintBoundary(
        child: CustomPaint(
          painter: _SkyPainter(_time, widget.minutesFor(now)),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.time, this.m) : super(repaint: time);
  final ValueNotifier<double> time;
  final double m;

  static final Map<String, TextPainter> _text = {};

  @override
  bool shouldRepaint(covariant _SkyPainter old) => old.m != m;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final nightW = _nightWeight(m);
    final dayW = 1 - nightW;
    final sx = size.width / 370.0; // skala horizontal dari mockup (lebar ponsel ±370)

    // ---- gradasi langit
    final dp = ((m - 300) / (1110 - 300)).clamp(0.0, 1.0);
    Color dTop, dMid, dBot;
    if (dp <= 0.45) {
      final k = dp / 0.45;
      dTop = _lc(0xFFCFE8FF, 0xFFBAE6FD, k);
      dMid = _lc(0xFFFFE4CC, 0xFFE0F7FA, k);
      dBot = _lc(0xFFFFF5EB, 0xFFFEFCE8, k);
    } else if (dp <= 0.74) {
      final k = (dp - 0.45) / 0.29;
      dTop = _lc(0xFFBAE6FD, 0xFF7DD3FC, k);
      dMid = _lc(0xFFE0F7FA, 0xFFE0F2FE, k);
      dBot = _lc(0xFFFEFCE8, 0xFFF8FAFC, k);
    } else {
      final k = (dp - 0.74) / 0.26;
      dTop = _lc(0xFF7DD3FC, 0xFFC4B5FD, k);
      dMid = _lc(0xFFE0F2FE, 0xFFFDA4AF, k);
      dBot = _lc(0xFFF8FAFC, 0xFFFED7AA, k);
    }
    final nightElapsed =
        m >= 1110 ? m - 1110 : (m < 300 ? m + 330 : (m < 700 ? 629.0 : 0.0));
    final np = (nightElapsed / 630).clamp(0.0, 1.0);
    Color nTop, nMid, nBot;
    if (np <= 0.5) {
      final k = np / 0.5;
      nTop = _lc(0xFF1E1B4B, 0xFF090D1E, k);
      nMid = _lc(0xFF312E81, 0xFF172042, k);
      nBot = _lc(0xFF4C1D95, 0xFF1E1B4B, k);
    } else {
      final k = (np - 0.5) / 0.5;
      nTop = _lc(0xFF090D1E, 0xFF1E1B4B, k);
      nMid = _lc(0xFF172042, 0xFF312E81, k);
      nBot = _lc(0xFF1E1B4B, 0xFF3B2868, k);
    }
    final top = Color.lerp(dTop, nTop, nightW)!;
    final mid = Color.lerp(dMid, nMid, nightW)!;
    final bot = Color.lerp(dBot, nBot, nightW)!;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
            const Offset(0, 0), Offset(size.width * 0.12, size.height), [top, mid, bot],
            [0, 0.54, 1]),
    );

    // ---- matahari
    if (dayW > 0.01) {
      final sunX = size.width * _lerp(8, 76, dp) / 100;
      final sunY = size.height * _lerp(22, 6, math.sin(dp * math.pi)) / 100;
      Color c1, c2, glow;
      if (dp <= 0.45) {
        c1 = const Color(0xFFFFFBEB);
        c2 = const Color(0xFFFDBA74);
        glow = const Color(0xFFFB923C).withOpacity(0.34);
      } else if (dp <= 0.74) {
        c1 = Colors.white;
        c2 = const Color(0xFFFDE047);
        glow = const Color(0xFFFACC15).withOpacity(0.40);
      } else {
        c1 = const Color(0xFFFFF1F2);
        c2 = const Color(0xFFFB7185);
        glow = const Color(0xFFFB7185).withOpacity(0.40);
      }
      final center = Offset(sunX + 56, sunY + 56);
      canvas.drawCircle(
          center,
          78,
          Paint()
            ..color = glow.withOpacity(glow.opacity * dayW)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30));
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: 56)));
      canvas.drawCircle(
        center,
        56,
        Paint()
          ..shader = ui.Gradient.radial(center, 79, [
            c1.withOpacity(dayW),
            c2.withOpacity(dayW),
            c2.withOpacity(0)
          ], [0.2, 0.65, 0.78]),
      );
      canvas.restore();
    }

    // ---- bulan
    if (nightW > 0.01) {
      final moonX = size.width * _lerp(74, 14, np) / 100;
      final moonY = size.height * _lerp(16, 7, math.sin(np * math.pi)) / 100;
      final c = Offset(moonX + 40, moonY + 40);
      canvas.drawCircle(
          c,
          52,
          Paint()
            ..color = const Color(0xFFFEF3C7).withOpacity(0.35 * nightW)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22));
      canvas.drawCircle(
        c,
        40,
        Paint()
          ..shader = ui.Gradient.radial(c, 40, [
            const Color(0xFFFFFBEB).withOpacity(nightW),
            const Color(0xFFFDE68A).withOpacity(nightW)
          ]),
      );
      final crater = Paint()..color = const Color(0xFFFCD34D).withOpacity(0.32 * nightW);
      canvas.drawCircle(c + const Offset(-14, -12), 7, crater);
      canvas.drawCircle(c + const Offset(12, 14), 5, crater);
      canvas.drawCircle(c + const Offset(16, -4), 4, crater);
    }

    // ---- awan (siang)
    if (dayW > 0.01) {
      _cloud(canvas, Offset(size.width * 0.16 + 10 * math.sin(t * 2 * math.pi / 9), 150 - 3 * math.sin(t * 2 * math.pi / 9)), 1.0, 0.62 * dayW);
      _cloud(canvas, Offset(size.width * 0.62 - 12 * math.sin(t * 2 * math.pi / 11), 108 + 2 * math.sin(t * 2 * math.pi / 11)), 0.8, 0.5 * dayW);
    }

    // ---- animasi per fase
    final wPagi = _phaseWeight(m, 300, 660);
    final wSiang = _phaseWeight(m, 660, 900);
    final wSore = _phaseWeight(m, 900, 1110);
    if (wPagi > 0.01) _birds(canvas, t, sx, wPagi);
    if (wSiang > 0.01) _planes(canvas, t, sx, wSiang);
    if (wSore > 0.01) _kites(canvas, size, t, sx, wSore);
    if (nightW > 0.01) _night(canvas, size, t, sx, nightW);
  }

  // ----------------------------------------------------------- awan
  void _cloud(Canvas c, Offset o, double s, double a) {
    final p = Paint()..color = Colors.white.withOpacity(a);
    c.save();
    c.translate(o.dx, o.dy);
    c.scale(s);
    c.drawCircle(const Offset(18, 18), 15, p);
    c.drawCircle(const Offset(38, 11), 19, p);
    c.drawCircle(const Offset(60, 18), 14, p);
    c.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(4, 18, 70, 15), const Radius.circular(8)), p);
    c.restore();
  }

  // ----------------------------------------------------------- pagi: burung
  static const _birdCfg = <List<double>>[
    // top, durasi, delay, skala, kecepatan kepak
    [24, 10.5, 0, 1.05, 0.34],
    [48, 11.2, -1.6, 0.88, 0.30],
    [16, 12.0, -3.4, 0.78, 0.28],
    [66, 9.8, -5.2, 0.95, 0.35],
    [38, 13.0, -7.1, 0.72, 0.27],
    [82, 11.6, -8.5, 0.85, 0.32],
  ];

  void _birds(Canvas c, double t, double sx, double w) {
    for (var i = 0; i < _birdCfg.length; i++) {
      final b = _birdCfg[i];
      final dur = b[1];
      final p = (((t - b[2]) % dur) + dur) % dur / dur;
      final x = _kf([0, .25, .5, .75, 1], [-65, 70, 185, 295, 410], p) * sx;
      final y = 40 + b[0] + _kf([0, .25, .5, .75, 1], [0, -9, 4, -7, -14], p);
      final a = (p < 0.1 ? p / 0.1 : (p > 0.9 ? (1 - p) / 0.1 : 1.0)) * w;
      final f = (1 - math.cos(2 * math.pi * t / b[4])) / 2;
      _bird(c, Offset(x, y), b[3], f, a);
      // not musik kecil yang melayang
      final nf = (1 - math.cos(2 * math.pi * (t + i * 0.3) / 1.4)) / 2;
      _note(c, i.isEven ? '♪' : '♫', Offset(x + 8, y - 16 - 9 * nf), (0.25 + 0.75 * nf) * a,
          i % 2 == 0 ? const Color(0xFFB45309) : const Color(0xFF075985));
    }
  }

  void _bird(Canvas c, Offset o, double scale, double f, double a) {
    c.save();
    c.translate(o.dx, o.dy);
    c.scale(scale);
    final tipY = 3 - 12 * f;
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(-5, tipY * 0.3 - 3, -11, tipY)
      ..moveTo(0, 0)
      ..quadraticBezierTo(5, tipY * 0.3 - 3, 11, tipY);
    c.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF475569).withOpacity(0.85 * a)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round);
    c.drawCircle(Offset.zero, 2.4, Paint()..color = const Color(0xFF334155).withOpacity(a));
    c.restore();
  }

  void _note(Canvas c, String ch, Offset o, double a, Color color) {
    final key = '$ch${color.value}';
    final tp = _text.putIfAbsent(key, () {
      final p = TextPainter(
        text: TextSpan(
            text: ch,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
        textDirection: TextDirection.ltr,
      )..layout();
      return p;
    });
    c.saveLayer(Rect.fromLTWH(o.dx - 2, o.dy - 2, tp.width + 4, tp.height + 4),
        Paint()..color = Colors.white.withOpacity(a.clamp(0.0, 1.0)));
    tp.paint(c, o);
    c.restore();
  }

  // ----------------------------------------------------------- siang: pesawat
  void _planes(Canvas c, double t, double sx, double w) {
    // pesawat utama: kiri-bawah ke kanan-atas, 11,5 dtk
    final p1 = _cyc(t, 11.5, 0);
    if (p1 >= 0) {
      final x = _lerp(-150, 430, p1) * sx;
      final y = 88 + _lerp(95, -25, p1);
      final a = (p1 < 0.08 ? p1 / 0.08 : (p1 > 0.9 ? (1 - p1) / 0.1 : 1.0)) * w;
      c.save();
      c.translate(x, y);
      c.rotate(-13 * math.pi / 180);
      c.scale(_lerp(0.92, 1.04, p1));
      _plane(c, a, 1.0, contrail: 144);
      c.restore();
    }
    // pesawat jauh: kanan ke kiri, lebih kecil dan pucat
    final p2 = _cyc(t, 17, 4.5);
    if (p2 >= 0) {
      final x = _lerp(410, -130, p2) * sx;
      final y = 66 + _lerp(48, 115, p2);
      final a = (p2 < 0.12 ? p2 / 0.12 : (p2 > 0.88 ? (1 - p2) / 0.12 : 1.0)) * 0.72 * w;
      c.save();
      c.translate(x, y);
      c.rotate(168 * math.pi / 180);
      c.scale(0.55);
      _plane(c, a, 1.0, contrail: 96);
      c.restore();
    }
  }

  void _plane(Canvas c, double a, double s, {required double contrail}) {
    // jejak asap putih memudar di belakang pesawat
    final trail = Rect.fromLTWH(-17 - contrail, -4, contrail, 8);
    c.drawRRect(
      RRect.fromRectAndRadius(trail, const Radius.circular(4)),
      Paint()
        ..shader = ui.Gradient.linear(trail.centerLeft, trail.centerRight, [
          Colors.white.withOpacity(0),
          Colors.white.withOpacity(0.45 * a),
          Colors.white.withOpacity(0.95 * a),
        ], [0, 0.45, 1]),
    );
    final body = Paint()..color = Colors.white.withOpacity(a);
    final shade = Paint()..color = const Color(0xFFCBD5E1).withOpacity(a);
    final blue = Paint()..color = const Color(0xFF38BDF8).withOpacity(a);
    // sayap
    c.drawPath(
        Path()
          ..moveTo(-3, 0)
          ..lineTo(-11, -15)
          ..lineTo(-6, -15)
          ..lineTo(7, 0)
          ..close(),
        shade);
    c.drawPath(
        Path()
          ..moveTo(-3, 0)
          ..lineTo(-11, 15)
          ..lineTo(-6, 15)
          ..lineTo(7, 0)
          ..close(),
        shade);
    // ekor
    c.drawPath(
        Path()
          ..moveTo(-15, -1)
          ..lineTo(-22, -10)
          ..lineTo(-15, -10)
          ..lineTo(-9, -1)
          ..close(),
        blue);
    // badan
    c.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-18, -3.6, 36, 7.2), const Radius.circular(3.6)), body);
    c.drawCircle(const Offset(17, 0), 3.6, body);
    final win = Paint()..color = const Color(0xFF7DD3FC).withOpacity(a);
    for (var i = 0; i < 4; i++) {
      c.drawCircle(Offset(-8.0 + i * 5.5, -0.4), 1.1, win);
    }
  }

  // ----------------------------------------------------------- sore: layang-layang
  void _kites(Canvas c, Size size, double t, double sx, double w) {
    // (kiri/kanan, top, warna A, warna B, periode, fase, putar dasar)
    final kites = <({double x, double y, Color a, Color b, double per, double rot})>[
      (x: 56 * sx, y: 92, a: const Color(0xFFFB7185), b: const Color(0xFFFBBF24), per: 5.4, rot: 12),
      (x: size.width - 64 * sx - 30, y: 116, a: const Color(0xFF38BDF8), b: const Color(0xFFFDE047), per: 6.2, rot: -10),
      (x: 175 * sx, y: 78, a: const Color(0xFFC4B5FD), b: const Color(0xFFFDBA74), per: 4.8, rot: 15),
    ];
    for (var i = 0; i < kites.length; i++) {
      final k = kites[i];
      final ph = 2 * math.pi * t / k.per;
      final dx = 9 * math.sin(ph + i);
      final dy = -7 * (1 - math.cos(ph));
      final rot = (k.rot + 8 * math.sin(ph + i * 0.7)) * math.pi / 180;
      c.save();
      c.translate(k.x + 15 + dx, k.y + dy);
      c.rotate(rot);
      _kite(c, k.a, k.b, w, t + i);
      c.restore();
    }
  }

  void _kite(Canvas c, Color a, Color b, double w, double t) {
    // ekor berkibar
    final sway = math.sin(t * 2 * math.pi / 1.35) * 5;
    final tail = Path()
      ..moveTo(0, 26)
      ..cubicTo(sway, 36, -sway, 46, sway * 0.8, 58)
      ..cubicTo(-sway, 66, sway, 72, 0, 80);
    c.drawPath(
        tail,
        Paint()
          ..color = Colors.white.withOpacity(0.8 * w)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2);
    for (var i = 0; i < 3; i++) {
      final y = 40.0 + i * 15;
      final off = math.sin(t * 2 * math.pi / 1.35 + i) * 4;
      final bow = Paint()..color = (i.isEven ? a : b).withOpacity(w);
      c.drawPath(
          Path()
            ..moveTo(off, y)
            ..lineTo(off - 5, y - 3)
            ..lineTo(off - 5, y + 3)
            ..close()
            ..moveTo(off, y)
            ..lineTo(off + 5, y - 3)
            ..lineTo(off + 5, y + 3)
            ..close(),
          bow);
    }
    // badan layang-layang (belah ketupat dua warna)
    c.drawPath(
        Path()
          ..moveTo(0, -22)
          ..lineTo(-15, 0)
          ..lineTo(0, 26)
          ..close(),
        Paint()..color = a.withOpacity(w));
    c.drawPath(
        Path()
          ..moveTo(0, -22)
          ..lineTo(15, 0)
          ..lineTo(0, 26)
          ..close(),
        Paint()..color = b.withOpacity(w));
    final line = Paint()
      ..color = Colors.white.withOpacity(0.7 * w)
      ..strokeWidth = 1;
    c.drawLine(const Offset(0, -22), const Offset(0, 26), line);
    c.drawLine(const Offset(-15, 0), const Offset(15, 0), line);
  }

  // ----------------------------------------------------------- malam: bintang
  static const _stars = <List<double>>[
    // top, x (negatif = dari kanan), ukuran, durasi, delay
    [42, 28, 4, 2.4, 0.2],
    [64, 74, 6, 3.1, 0.8],
    [36, 132, 4, 2.1, 1.4],
    [84, 168, 6, 3.5, 0.4],
    [48, 224, 4, 2.7, 1.1],
    [112, 46, 4, 2.9, 1.7],
    [126, 118, 6, 2.3, 0.5],
    [105, -44, 4, 3.2, 1.3],
    [146, -86, 4, 2.5, 0.9],
    [152, 24, 6, 3.4, 1.9],
  ];

  void _night(Canvas c, Size size, double t, double sx, double w) {
    for (final s in _stars) {
      final x = s[1] >= 0 ? s[1] * sx : size.width + s[1] * sx;
      final q = (1 - math.cos(2 * math.pi * (t + s[4]) / s[3])) / 2;
      final r = s[2] / 2 * (0.85 + 0.4 * q);
      final a = (0.25 + 0.75 * q) * w;
      final o = Offset(x, s[0] + 24);
      c.drawCircle(
          o,
          r * 2.4,
          Paint()
            ..color = Colors.white.withOpacity(0.5 * a)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      c.drawCircle(o, r, Paint()..color = Colors.white.withOpacity(a));
    }
    // bintang jatuh: (top, x, durasi, delay)
    const shoots = <List<double>>[
      [38, 22, 5.5, 0.3],
      [66, 115, 7.2, 2.8],
      [28, 75, 6.4, 4.9],
    ];
    for (final s in shoots) {
      final p = _cyc(t, s[2], s[3]);
      if (p < 0 || p > 0.42) continue;
      double px, py, a;
      if (p < 0.08) {
        final k = p / 0.08;
        px = 28 * k;
        py = 18 * k;
        a = k;
      } else if (p < 0.32) {
        final k = (p - 0.08) / 0.24;
        px = _lerp(28, 195, k);
        py = _lerp(18, 122, k);
        a = 1;
      } else {
        final k = (p - 0.32) / 0.10;
        px = _lerp(195, 245, k);
        py = _lerp(122, 154, k);
        a = 1 - k;
      }
      final head = Offset(s[1] * sx + px + 70, s[0] + 24 + py + 40);
      const ang = 32 * math.pi / 180;
      final dir = Offset(math.cos(ang), math.sin(ang));
      final tailPt = head - dir * 95;
      c.drawLine(
          tailPt,
          head,
          Paint()
            ..shader = ui.Gradient.linear(tailPt, head, [
              Colors.white.withOpacity(0),
              const Color(0xFFBAE6FD).withOpacity(0.75 * a * w),
              Colors.white.withOpacity(a * w),
            ], [0, 0.65, 1])
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round);
      c.drawCircle(
          head,
          6,
          Paint()
            ..color = const Color(0xFFBAE6FD).withOpacity(0.8 * a * w)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      c.drawCircle(head, 2.6, Paint()..color = Colors.white.withOpacity(a * w));
    }
  }
}

// ------------------------------------------------------------------ kartu kaca
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.strong = false,
    this.onTap,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool strong;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final night = context.isDark;
    final fill = night
        ? const Color(0xFF0F172A).withOpacity(strong ? 0.66 : 0.52)
        : Colors.white.withOpacity(strong ? 0.72 : 0.56);
    final border = night
        ? Colors.white.withOpacity(strong ? 0.18 : 0.14)
        : Colors.white.withOpacity(strong ? 0.88 : 0.75);
    final r = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(borderRadius: r, side: BorderSide(color: border)),
          child: InkWell(
            onTap: onTap,
            borderRadius: r,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ jam digital + analog
class SkyClockCard extends StatelessWidget {
  const SkyClockCard({super.key, required this.now, this.phase});
  final DateTime now;
  final SkyPhase? phase;

  @override
  Widget build(BuildContext context) {
    final phase = this.phase ?? phaseOfMinutes(minutesOf(now));
    final dot = switch (phase) {
      SkyPhase.pagi => const Color(0xFF0EA5E9),
      SkyPhase.siang => const Color(0xFFF59E0B),
      SkyPhase.sore => const Color(0xFFF43F5E),
      SkyPhase.malam => const Color(0xFF818CF8),
    };
    final dateText =
        '${kNamaHari[now.weekday - 1]}, ${now.day} ${kNamaBulan[now.month - 1]} ${now.year}';
    return GlassCard(
      strong: true,
      radius: 28,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Pulse(color: dot),
              const SizedBox(width: 8),
              Text('Waktu real-time',
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700, color: context.muted)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: context.ink.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(zoneTag(now),
                    style: TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.w800, color: context.ink)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('${two(now.hour)}:${two(now.minute)}',
                            style: TextStyle(
                              fontSize: 46,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              color: context.ink,
                              fontFeatures: const [ui.FontFeature.tabularFigures()],
                            )),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: context.ink.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(two(now.second),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: context.ink,
                                fontFeatures: const [ui.FontFeature.tabularFigures()],
                              )),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(dateText,
                        style: TextStyle(fontSize: 13.5, color: context.muted, height: 1.3)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 92,
                height: 92,
                child: CustomPaint(painter: _AnalogPainter(now, context.ink, context.isDark)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.color});
  final Color color;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
        ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 1).animate(_c),
      child: Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}

class _AnalogPainter extends CustomPainter {
  _AnalogPainter(this.now, this.ink, this.dark);
  final DateTime now;
  final Color ink;
  final bool dark;

  @override
  bool shouldRepaint(covariant _AnalogPainter old) =>
      old.now.second != now.second || old.dark != dark;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(
        c,
        r - 1,
        Paint()
          ..color = dark
              ? const Color(0xFF0F172A).withOpacity(0.75)
              : Colors.white.withOpacity(0.8));
    canvas.drawCircle(
        c,
        r - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = (dark ? Colors.white : Colors.white).withOpacity(dark ? 0.25 : 0.9));
    final tick = Paint()
      ..color = ink.withOpacity(0.55)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final major = i % 3 == 0;
      tick.strokeWidth = major ? 2.2 : 1.2;
      final p1 = c + Offset(math.sin(a), -math.cos(a)) * (r - (major ? 11 : 8));
      final p2 = c + Offset(math.sin(a), -math.cos(a)) * (r - 4);
      canvas.drawLine(p1, p2, tick);
    }
    final sec = now.second + now.millisecond / 1000;
    final min = now.minute + sec / 60;
    final hr = (now.hour % 12) + min / 60;
    void hand(double angle, double len, double width, Color col) {
      canvas.drawLine(
          c,
          c + Offset(math.sin(angle), -math.cos(angle)) * len,
          Paint()
            ..color = col
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round);
    }

    hand(hr * math.pi / 6, r * 0.48, 3.4, ink);
    hand(min * math.pi / 30, r * 0.70, 2.4, ink.withOpacity(0.8));
    hand(sec * math.pi / 30, r * 0.78, 1.2,
        dark ? const Color(0xFFFBBF24) : const Color(0xFFF97316));
    canvas.drawCircle(c, 3.4, Paint()..color = ink);
  }
}

// ------------------------------------------------------------------ kalender bulanan
class SkyCalendarCard extends StatefulWidget {
  const SkyCalendarCard({super.key, required this.now, required this.deadlines});
  final DateTime now;

  /// Jumlah deadline tugas per tanggal (kunci yyyy-MM-dd).
  final Map<String, int> deadlines;

  @override
  State<SkyCalendarCard> createState() => _SkyCalendarCardState();
}

class _SkyCalendarCardState extends State<SkyCalendarCard> {
  late int _year = widget.now.year;
  late int _month = widget.now.month;
  late DateTime _selected =
      DateTime(widget.now.year, widget.now.month, widget.now.day);

  static String key(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

  void _shift(int delta) {
    final d = DateTime(_year, _month + delta, 1);
    setState(() {
      _year = d.year;
      _month = d.month;
    });
  }

  void _today() {
    final n = widget.now;
    setState(() {
      _year = n.year;
      _month = n.month;
      _selected = DateTime(n.year, n.month, n.day);
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime(widget.now.year, widget.now.month, widget.now.day);
    final first = DateTime(_year, _month, 1);
    final lead = first.weekday - 1; // Senin = 0
    final days = DateTime(_year, _month + 1, 0).day;
    final rows = ((lead + days) / 7).ceil();
    final selCount = widget.deadlines[key(_selected)] ?? 0;

    Widget navBtn(IconData i, VoidCallback f) => Pressable2(
          onTap: f,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: context.ink.withOpacity(0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(i, size: 20, color: context.ink),
          ),
        );

    return GlassCard(
      radius: 28,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${kNamaBulan[_month - 1]} $_year',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800, color: context.ink)),
                    const SizedBox(height: 2),
                    Text(
                        'Dipilih: ${_selected.day} ${kBulanPendek[_selected.month - 1]} ${_selected.year}'
                        '${selCount > 0 ? ' · $selCount deadline' : ''}',
                        style: TextStyle(fontSize: 12.5, color: context.muted)),
                  ],
                ),
              ),
              Pressable2(
                onTap: _today,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: context.ink.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text('Hari Ini',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w800, color: context.ink)),
                ),
              ),
              const SizedBox(width: 6),
              navBtn(Icons.chevron_left_rounded, () => _shift(-1)),
              const SizedBox(width: 4),
              navBtn(Icons.chevron_right_rounded, () => _shift(1)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final d in const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'])
                Expanded(
                  child: Center(
                    child: Text(d,
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: d == 'Min'
                                ? const Color(0xFFF43F5E)
                                : context.muted)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var r = 0; r < rows; r++)
            Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(child: _cell(context, r * 7 + c - lead + 1, days, today)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, int day, int days, DateTime today) {
    if (day < 1 || day > days) return const SizedBox(height: 40);
    final d = DateTime(_year, _month, day);
    final isToday = d == today;
    final isSel = d == _selected;
    final has = (widget.deadlines[key(d)] ?? 0) > 0;
    final sunday = d.weekday == 7;
    Color fg = sunday ? const Color(0xFFF43F5E) : context.ink;
    if (isToday) fg = Colors.white;
    return Pressable2(
      onTap: () => setState(() => _selected = d),
      child: SizedBox(
        height: 40,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isToday ? AppColors.primary : Colors.transparent,
              border: isSel && !isToday
                  ? Border.all(color: context.accent, width: 1.8)
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text('$day',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: isToday || isSel ? FontWeight.w800 : FontWeight.w600,
                        color: fg)),
                if (has)
                  Positioned(
                    bottom: 3,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isToday ? Colors.white : const Color(0xFFF59E0B),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Area ketuk sederhana tanpa efek percik (agar tidak bentrok dengan latar kaca).
class Pressable2 extends StatelessWidget {
  const Pressable2({super.key, required this.child, required this.onTap});
  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child);
}
