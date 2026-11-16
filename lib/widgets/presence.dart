import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'avatar.dart';
import 'ui.dart';

extension PresenceX on Presence {
  String get label => switch (this) {
        Presence.hadir => 'Hadir',
        Presence.izin => 'Izin',
        Presence.sakit => 'Sakit',
      };

  Tone get tone => switch (this) {
        Presence.hadir => Tone.green,
        Presence.izin => Tone.yellow,
        Presence.sakit => Tone.red,
      };

  IconData get icon => switch (this) {
        Presence.hadir => Icons.check_circle_outline_rounded,
        Presence.izin => Icons.mail_outline_rounded,
        Presence.sakit => Icons.sick_outlined,
      };
}

/// Tiga pilihan status (Hadir / Izin / Sakit). Yang aktif berwarna, sisanya polos.
class PresenceChips extends StatelessWidget {
  const PresenceChips({super.key, required this.value, required this.onChanged});
  final Presence value;
  final ValueChanged<Presence> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final p in Presence.values) ...[
          Expanded(child: _Chip(p, p == value, () => onChanged(p))),
          if (p != Presence.values.last) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.p, this.selected, this.onTap);
  final Presence p;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = toneOf(context, p.tone);
    return Pressable(
      onTap: onTap,
      scale: 0.96,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.bg : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? c.fg : context.border,
            width: selected ? 1.6 : 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(p.icon, size: 17, color: selected ? c.fg : context.muted),
            const SizedBox(width: 5),
            Text(p.label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? c.fg : context.muted,
                )),
          ],
        ),
      ),
    );
  }
}

/// Kartu satu mahasiswa: avatar, nama, NIM, rekap, dan pilihan status.
class StudentPresenceCard extends StatelessWidget {
  const StudentPresenceCard({
    super.key,
    required this.student,
    required this.presence,
    required this.onPresence,
    this.totals,
    this.trailing,
    this.badge,
  });
  final Student student;
  final Presence presence;
  final ValueChanged<Presence> onPresence;
  final ({int izin, int sakit})? totals;
  final Widget? trailing;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final tone = toneOf(context,
        presence == Presence.hadir ? Tone.indigo : presence.tone);
    final away = presence != Presence.hadir;
    final t = totals;
    final recap = (t != null && (t.izin + t.sakit) > 0)
        ? 'Izin ${t.izin} · Sakit ${t.sakit}'
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        radius: 22,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (student.avatar != null)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: away ? tone.fg : Colors.transparent, width: 2),
                    ),
                    child: UserAvatar(
                        name: student.name, path: student.avatar, size: 42),
                  )
                else
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration:
                        BoxDecoration(color: tone.bg, shape: BoxShape.circle),
                    child: Text(initialOf(student.name),
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: tone.fg)),
                  ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(student.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: away ? context.muted : context.ink,
                          )),
                      Text(
                          recap == null
                              ? 'NIM ${student.nim}'
                              : 'NIM ${student.nim} · $recap',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, color: context.muted)),
                    ],
                  ),
                ),
                trailing ?? const SizedBox(width: 8),
              ],
            ),
            if (badge != null) ...[
              const SizedBox(height: 10),
              badge!,
            ],
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: PresenceChips(value: presence, onChanged: onPresence),
            ),
          ],
        ),
      ),
    );
  }
}
