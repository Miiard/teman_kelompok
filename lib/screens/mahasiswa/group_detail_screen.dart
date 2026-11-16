import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/avatar.dart';
import '../../widgets/ui.dart';

/// Detail kelompok: anggota, grup WhatsApp, dan catatan dosen.
class GroupDetailScreen extends StatefulWidget {
  const GroupDetailScreen({
    super.key,
    required this.courseId,
    required this.groupName,
    required this.memberCount,
    this.fromSession = false,
    this.gacha = true,
  });
  final String courseId;
  final String groupName;
  final int memberCount;
  final bool fromSession;
  final bool gacha;

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  late final TextEditingController _link;
  String? _error;

  String get _key => '${widget.courseId}|${widget.groupName}';

  @override
  void initState() {
    super.initState();
    // getInheritedWidget... boleh dipanggil di initState (tanpa berlangganan).
    final app = context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
    _link = TextEditingController(text: app.groupLinks[_key] ?? '');
  }

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _open(AppState app) async {
    var text = _link.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Tempel tautan grup WhatsApp dulu.');
      return;
    }
    if (!text.startsWith('http')) text = 'https://$text';
    final ok = text.contains('chat.whatsapp.com') || text.contains('wa.me');
    if (!ok) {
      setState(() => _error = 'Itu bukan tautan grup WhatsApp.');
      return;
    }
    setState(() => _error = null);
    app.saveGroupLink(widget.courseId, widget.groupName, text);
    try {
      final launched =
          await launchUrl(Uri.parse(text), mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        showToast(context, 'Tidak bisa membuka WhatsApp', error: true);
      }
    } catch (_) {
      if (mounted) showToast(context, 'Tidak bisa membuka WhatsApp', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final course = app.courseOrNull(widget.courseId);
    if (course == null) return const Scaffold(body: SizedBox.shrink());
    final members =
        app.groupMembers(widget.courseId, widget.groupName, widget.memberCount);
    final me = app.user;
    final leaderNim = members.isEmpty
        ? null
        : (app.groupLeaderNim(widget.courseId, widget.groupName) ??
            members.first.nim);
    final isLeader = me != null && leaderNim == me.nim;
    final tasks = app
        .tasksFor(widget.courseId)
        .where((t) => !app.acceptedForMe(t))
        .toList();
    final note = tasks.isEmpty ? null : tasks.first.note;
    final session = app.session;
    var i = 0;

    String footer;
    if (widget.fromSession && session != null && session.courseId == widget.courseId) {
      footer = app.sessionActive
          ? 'Pindah kelompok bisa dilakukan sampai ${fmtDateTime(session.endsAt)}.'
          : 'Waktu pemilihan sudah berakhir, kelompok ini sudah final.';
    } else {
      footer = widget.gacha
          ? 'Kelompok ini dibagi otomatis lewat gacha oleh dosen.'
          : 'Kelompok ini kamu pilih sendiri lewat sesi join.';
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          children: [
            Reveal(
              index: i++,
              child: ScreenHeader(
                title: app.groupTitle(widget.courseId, widget.groupName),
                subtitle: course.name,
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(height: 18),
            Reveal(
              index: i++,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Pill('${members.length} anggota', tone: Tone.green),
                    const SizedBox(height: 14),
                    for (var m = 0; m < members.length; m++)
                      _MemberRow(
                        index: m,
                        name: members[m].name,
                        nim: members[m].nim,
                        avatar: members[m].avatar,
                        leader: members[m].nim == leaderNim,
                        isMe: me != null && members[m].nim == me.nim,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: i++,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: toneOf(context, Tone.green).bg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.chat_rounded,
                              size: 20, color: toneOf(context, Tone.green).fg),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text('Grup WhatsApp',
                              style: TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isLeader
                          ? 'Tempel tautan grup untuk anggota.'
                          : 'Ketua menempelkan tautan grup untuk anggota.',
                      style: TextStyle(fontSize: 15, color: context.muted),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Tautan grup',
                      hint: 'chat.whatsapp.com/...',
                      controller: _link,
                      readOnly: !isLeader,
                      keyboardType: TextInputType.url,
                      errorText: _error,
                      prefixIcon: Icons.link_rounded,
                      onChanged: (v) {
                        if (_error != null) setState(() => _error = null);
                      },
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label: 'Buka Grup',
                      icon: Icons.open_in_new_rounded,
                      onPressed: () => _open(app),
                    ),
                    if (isLeader) ...[
                      const SizedBox(height: 10),
                      Center(
                        child: Pressable(
                          onTap: () async {
                            final d = await Clipboard.getData(Clipboard.kTextPlain);
                            final t = d?.text?.trim() ?? '';
                            if (t.isEmpty) {
                              if (context.mounted) {
                                showToast(context, 'Clipboard kosong', error: true);
                              }
                              return;
                            }
                            setState(() {
                              _link.text = t;
                              _error = null;
                            });
                            app.saveGroupLink(widget.courseId, widget.groupName, t);
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text('Tempel dari clipboard',
                                style: TextStyle(
                                    color: context.accent,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: i++,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Catatan Dosen',
                        style:
                            TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                      note ?? 'Belum ada catatan dari dosen untuk kelompok ini.',
                      style: TextStyle(
                          fontSize: 16, height: 1.4, color: context.muted),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Reveal(
              index: i++,
              child: Text(footer,
                  style: TextStyle(fontSize: 15, height: 1.4, color: context.muted)),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.index,
    required this.name,
    required this.nim,
    required this.avatar,
    required this.leader,
    required this.isMe,
  });
  final int index;
  final String name;
  final String nim;
  final String? avatar;
  final bool leader;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    return Reveal(
      index: index + 2,
      dy: 0.12,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            if (avatar != null)
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: isMe ? AppColors.primary : Colors.transparent,
                      width: 2),
                ),
                child: UserAvatar(name: name, path: avatar, size: 42),
              )
            else
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.softIndigo,
                shape: BoxShape.circle,
                border: isMe
                    ? Border.all(color: AppColors.primary, width: 2)
                    : null,
              ),
              child: Text(initialOf(name),
                  style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: context.accent)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(isMe ? '$name (kamu)' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  Text('NIM $nim',
                      style: TextStyle(fontSize: 14.5, color: context.muted)),
                ],
              ),
            ),
            if (leader) const Pill('Ketua', tone: Tone.yellow),
          ],
        ),
      ),
    );
  }
}
