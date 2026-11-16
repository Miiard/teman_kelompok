import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/avatar.dart';
import '../../widgets/sky_scene.dart';
import '../../widgets/ui.dart';
import 'notification_screen.dart';

/// Jumlah deadline per tanggal (kunci yyyy-MM-dd) untuk titik penanda di kalender.
Map<String, int> deadlineCounts(Iterable<TaskItem> tasks) {
  final m = <String, int>{};
  for (final t in tasks) {
    final k = '${t.deadline.year}-${two(t.deadline.month)}-${two(t.deadline.day)}';
    m[k] = (m[k] ?? 0) + 1;
  }
  return m;
}

/// Kerangka beranda dosen dan mahasiswa: langit hidup, logo + nama aplikasi, notifikasi,
/// sapaan, jam, kalender, lalu bagian khusus peran ([sections]).
class SkyHome extends StatelessWidget {
  const SkyHome({super.key, required this.sections, required this.deadlines});
  final List<Widget> sections;
  final Map<String, int> deadlines;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
              child: SkyBackground(tick: app.tick, minutesFor: app.skyMinutes)),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Reveal(
                  index: 0,
                  child: HeaderBar(
                    unread: app.hasUnread,
                    onBell: () {
                      app.markRead();
                      pushFull<void>(context, const NotificationScreen());
                    },
                  ),
                ),
                const SizedBox(height: 16),
                Reveal(
                  index: 1,
                  child: ValueListenableBuilder<DateTime>(
                    valueListenable: app.minuteTick,
                    builder: (_, now, __) => _Greeting(
                      now: now,
                      name: app.user?.name ?? '',
                      avatar: app.user?.avatar,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Reveal(
                  index: 2,
                  child: ValueListenableBuilder<DateTime>(
                    valueListenable: app.tick,
                    builder: (_, now, __) => SkyClockCard(
                        now: now,
                        phase: phaseOfMinutes(app.skyMinutes(now))),
                  ),
                ),
                const SizedBox(height: 14),
                Reveal(
                  index: 3,
                  child: ValueListenableBuilder<DateTime>(
                    valueListenable: app.minuteTick,
                    builder: (_, now, __) =>
                        SkyCalendarCard(now: now, deadlines: deadlines),
                  ),
                ),
                const SizedBox(height: 24),
                ...sections,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.now, required this.name, required this.avatar});
  final DateTime now;
  final String name;
  final String? avatar;

  @override
  Widget build(BuildContext context) {
    final meta =
        kPhaseMeta[phaseOfMinutes(AppScope.of(context).skyMinutes(now))]!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(2.5),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Color(0xFF12A594), Color(0xFF22C1C3)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: UserAvatar(name: name, path: avatar, size: 54),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: context.isDark
                      ? Colors.white.withOpacity(0.15)
                      : Colors.white.withOpacity(0.65),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                      color: Colors.white.withOpacity(context.isDark ? 0.25 : 0.8)),
                ),
                child: Text('${meta.emoji}  ${meta.badge}',
                    style: TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.w800, color: context.ink)),
              ),
              const SizedBox(height: 5),
              Text('${meta.greeting},',
                  style: TextStyle(fontSize: 14.5, color: context.muted, height: 1.1)),
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      color: context.ink)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GlassCard(
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            children: [
              Text(kNamaHari[now.weekday - 1].toUpperCase(),
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: context.muted)),
              const SizedBox(height: 2),
              Text('${now.day} ${kBulanPendek[now.month - 1]}',
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: context.ink)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Judul bagian di beranda (warna mengikuti langit).
class HomeSectionTitle extends StatelessWidget {
  const HomeSectionTitle(this.text, {super.key, this.subtitle});
  final String text;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text,
              style: TextStyle(
                  fontSize: 21, fontWeight: FontWeight.w800, color: context.ink)),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(subtitle!,
                  style: TextStyle(fontSize: 14, color: context.muted, height: 1.3)),
            ),
        ],
      ),
    );
  }
}
