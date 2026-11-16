import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../widgets/ui.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = AppScope.of(context).notifs;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 14),
              child: ScreenHeader(
                title: 'Notifikasi',
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? const Center(
                      child: EmptyState(
                        icon: Icons.notifications_none_rounded,
                        title: 'Belum ada notifikasi',
                        message: 'Pengingat dan kabar terbaru akan muncul di sini.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, i) {
                        final n = items[i];
                        return Reveal(
                          index: i,
                          dy: 0.14,
                          child: AppCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Pill(n.tag, tone: n.tone, fontSize: 13),
                                    const Spacer(),
                                    Text(n.time,
                                        style: TextStyle(
                                            color: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.color
                                                ?.withOpacity(0.55),
                                            fontSize: 14.5)),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(n.title,
                                    style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        height: 1.2)),
                                const SizedBox(height: 3),
                                Text(n.subtitle,
                                    style: TextStyle(
                                        fontSize: 15,
                                        height: 1.35,
                                        color: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.color
                                            ?.withOpacity(0.62))),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
