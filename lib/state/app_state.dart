import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import '../services/reminder_plan.dart';
import '../services/reminder_service.dart';
import '../theme/app_theme.dart';

enum Role { dosen, mahasiswa }

enum Presence { hadir, izin, sakit }

/// Suasana langit & tema: otomatis (ikut jam) atau dikunci ke satu waktu.
enum SkyMode { otomatis, pagi, siang, sore, malam }

Presence _presenceOf(String s) =>
    s == 'izin' ? Presence.izin : (s == 'sakit' ? Presence.sakit : Presence.hadir);

/// Nama kustom dan ketua sebuah kelompok pada satu hasil gacha.
class GroupMeta {
  GroupMeta({this.title, this.leaderNim});
  String? title;
  String? leaderNim;
}

class Student {
  const Student(this.name, this.nim,
      {this.resetRequested = false, this.avatar});
  final String? avatar;
  final String name;
  final String nim;

  /// Mahasiswa ini meminta reset kata sandi (dalam 24 jam terakhir).
  final bool resetRequested;
}

class Account {
  Account({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.nim = '',
    this.code = '',
    this.avatar,
    this.hasRecovery = false,
  });
  final String? avatar;

  /// Dosen sudah punya kode pemulihan (untuk masuk lagi kalau lupa password).
  final bool hasRecovery;
  final String id;
  final String name;
  final String email;
  final Role role;
  final String nim;
  final String code;
}

class Course {
  Course({
    required this.id,
    required this.name,
    required this.lecturer,
    required this.code,
    required this.students,
    this.groupCount = 0,
  });
  final String id;
  final String name;
  final String lecturer;
  String code;
  final List<Student> students;
  int groupCount;
}

class GroupStatus {
  GroupStatus(this.name, this.size, {this.accepted = false, this.acceptedAt});
  final String name;
  final int size;
  bool accepted;
  DateTime? acceptedAt;
}

class TaskItem {
  TaskItem({
    required this.id,
    required this.courseId,
    required this.title,
    required this.deadline,
    required this.note,
    required this.groups,
    this.drawId,
  });
  final String id;
  final String courseId;

  /// Pembagian kelompok yang dipakai tugas ini. null = tugas untuk seluruh kelas.
  final String? drawId;
  String title;
  DateTime deadline;
  String note;
  final List<GroupStatus> groups;
  int get acceptedCount => groups.where((g) => g.accepted).length;
}

class DrawGroup {
  DrawGroup(this.name, this.members);
  final String name;
  List<Student> members;
}

class GachaEntry {
  GachaEntry({
    this.id,
    required this.courseId,
    required this.courseName,
    required this.date,
    this.groups,
    this.gacha = true,
    this.locked = false,
    int? groupCount,
    int? studentCount,
    Map<int, GroupMeta>? meta,
    this.roster,
  })  : _groupCount = groupCount,
        _studentCount = studentCount,
        meta = meta ?? <int, GroupMeta>{};
  String? id;
  bool locked;
  final Map<int, GroupMeta> meta;

  /// Daftar anggota semua kelompok (juga untuk sesi join yang tidak bisa ditukar).
  final List<DrawGroup>? roster;
  List<DrawGroup>? get members => groups ?? roster;

  String titleOf(int i) {
    final t = meta[i]?.title;
    return (t != null && t.isNotEmpty) ? t : 'Kelompok ${i + 1}';
  }

  String? leaderOf(int i) => meta[i]?.leaderNim;
  final String courseId;
  final String courseName;
  final DateTime date;
  final bool gacha;
  final List<DrawGroup>? groups;
  final int? _groupCount;
  final int? _studentCount;

  int get groupCount => groups?.length ?? _groupCount ?? 0;
  int get studentCount =>
      groups?.fold<int>(0, (a, g) => a + g.members.length) ?? _studentCount ?? 0;
}

class MyGroupRecord {
  MyGroupRecord({
    required this.courseId,
    required this.groupName,
    required this.memberCount,
    required this.date,
    required this.gacha,
    this.fromSession = false,
    this.members = const [],
    this.title,
    this.leaderNim,
    this.drawId,
  });
  final String? drawId;
  final String? title;
  final String? leaderNim;
  String get displayName =>
      (title != null && title!.isNotEmpty) ? title! : groupName;
  final String courseId;
  final String groupName;
  final int memberCount;
  final DateTime date;
  final bool gacha;
  final bool fromSession;
  final List<Student> members;
}

class JoinGroupInfo {
  JoinGroupInfo(this.name, this.capacity, this.count);
  final String name;
  final int capacity;
  int count;
}

class JoinSession {
  JoinSession({
    required this.id,
    required this.pin,
    required this.courseId,
    required this.endsAt,
    required this.groups,
    this.pinVerified = false,
    this.myGroup,
  });
  final String id;
  final String pin;
  final String courseId;
  final DateTime endsAt;
  final List<JoinGroupInfo> groups;
  final bool pinVerified;
  int? myGroup;
}

class Notif {
  const Notif(this.tone, this.tag, this.title, this.subtitle, this.time);
  final Tone tone;
  final String tag;
  final String title;
  final String subtitle;
  final String time;
}

// ------------------------------------------------------------------ helper parsing
String _s(Object? v) => v == null ? '' : v.toString();
int _i(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v)) ?? 0;
List<Map<String, dynamic>> _l(Object? v) => v is List
    ? [for (final e in v) if (e is Map) Map<String, dynamic>.from(e)]
    : <Map<String, dynamic>>[];
DateTime _ms(Object? v) => DateTime.fromMillisecondsSinceEpoch(_i(v));
Student _student(Map<String, dynamic> m) => Student(_s(m['name']), _s(m['nim']),
    resetRequested: m['reset_requested'] == true,
    avatar: m['avatar'] == null ? null : _s(m['avatar']));

Tone _tone(String s) {
  switch (s) {
    case 'yellow':
      return Tone.yellow;
    case 'green':
      return Tone.green;
    case 'red':
      return Tone.red;
    case 'gray':
      return Tone.gray;
    default:
      return Tone.indigo;
  }
}

String _rel(DateTime t, DateTime now) {
  final d = now.difference(t);
  if (d.inMinutes < 1) return 'Baru saja';
  if (d.inMinutes < 60) return '${d.inMinutes} mnt';
  if (d.inHours < 24) return '${d.inHours} jam';
  if (d.inHours < 48) return 'Kemarin';
  return '${d.inDays} hari';
}

String _two(int n) => n.toString().padLeft(2, '0');
String _isoLocal(DateTime d) =>
    '${d.year}-${_two(d.month)}-${_two(d.day)}T${_two(d.hour)}:${_two(d.minute)}:00';

/// State aplikasi. Semua data berasal dari server (PHP + MySQL); tidak ada data palsu.
class AppState extends ChangeNotifier {
  AppState() {
    api.onUnauthorized = _onUnauthorized;
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final n = now;
      tick.value = n;
      // tema terang/gelap mengikuti waktu: gelap dari 18.30 sampai 04.59
      final nightNow = _nightFor(n);
      if (nightNow != _night) {
        _night = nightNow;
        themeMode = nightNow ? ThemeMode.dark : ThemeMode.light;
        notifyListeners();
      }
      // layar yang hanya menampilkan hari/jam/menit cukup dibangun ulang tiap menit
      if (n.minute != minuteTick.value.minute) minuteTick.value = n;
    });
  }

  final ApiService api = ApiService();
  late final ValueNotifier<DateTime> tick = ValueNotifier<DateTime>(now);
  late final ValueNotifier<DateTime> minuteTick = ValueNotifier<DateTime>(now);
  Timer? _tickTimer;
  Timer? _poll;
  final ReminderService _reminders = ReminderService();

  /// Pengingat deadline di perangkat ini (bisa dimatikan di Pengaturan).
  bool remindersOn = true;
  SharedPreferences? _prefs;
  String _lastSig = '';

  bool ready = false;
  bool offline = false;

  /// > 0 saat ada perubahan yang sedang dikirim; polling ditahan agar tampilan tidak berkedip
  /// dan sesi tidak terhapus saat token diganti.
  int _pending = 0;

  void _onUnauthorized() {
    if (_pending > 0) return;
    _clearSession();
  }

  DateTime get now => DateTime.now();

  @override
  void dispose() {
    _tickTimer?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------- awal
  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final sm = _prefs!.getString('sky_mode');
      skyMode = SkyMode.values.firstWhere((e) => e.name == sm,
          orElse: () => SkyMode.otomatis);
      _night = _nightFor(DateTime.now());
      themeMode = _night ? ThemeMode.dark : ThemeMode.light;
      api.baseUrl = _prefs!.getString('api_base') ?? api.baseUrl;
      api.token = _prefs!.getString('token');
      remindersOn = _prefs!.getBool('reminders_on') ?? true;
    } catch (_) {}
    if (api.token != null) {
      try {
        await refresh();
        _startPoll();
      } on ApiException catch (e) {
        if (e.status != 401) offline = true;
      }
    }
    ready = true;
    notifyListeners();
  }

  void _startPoll() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 6), (_) async {
      if (user == null || _pending > 0) return;
      try {
        await refresh();
        if (offline) {
          offline = false;
          notifyListeners();
        }
      } on ApiException catch (e) {
        if (e.status == 0 && !offline) {
          offline = true;
          notifyListeners();
        }
      }
    });
  }

  Future<void> refresh() async {
    final j = await api.get('/sync');
    if (_pending > 0) return;
    final copy = Map<String, dynamic>.from(j)..remove('server_time');
    final sig = jsonEncode(copy);
    if (sig == _lastSig && user != null) return;
    _lastSig = sig;
    _apply(j);
    notifyListeners();
    unawaited(_planReminders());
  }

  /// Menjadwalkan ulang pengingat deadline dari data terbaru.
  Future<void> _planReminders() async {
    final u = user;
    if (u == null || !remindersOn) {
      await _reminders.cancelAll();
      return;
    }
    await _reminders.requestPermission();
    final plan = planReminders(
      role: u.role,
      tasks: tasks,
      courseName: (id) => courseOrNull(id)?.name ?? 'Mata kuliah',
      mahasiswaNeedsReminder: (t) => myGroupNameForTask(t) != null && !acceptedForMe(t),
      now: now,
    );
    await _reminders.sync(plan);
  }

  Future<void> setRemindersOn(bool v) async {
    remindersOn = v;
    await _prefs?.setBool('reminders_on', v);
    notifyListeners();
    await _planReminders();
  }

  void _apply(Map<String, dynamic> j) {
    final u = Map<String, dynamic>.from(j['user'] as Map);
    user = Account(
      id: _s(u['id']),
      name: _s(u['name']),
      email: _s(u['email']),
      role: _s(u['role']) == 'dosen' ? Role.dosen : Role.mahasiswa,
      nim: _s(u['nim']),
      code: _s(u['code']),
      avatar: u['avatar'] == null ? null : _s(u['avatar']),
      hasRecovery: u['has_recovery'] == true,
    );

    courses = [
      for (final c in _l(j['courses']))
        Course(
          id: _s(c['id']),
          name: _s(c['name']),
          lecturer: _s(c['lecturer']),
          code: _s(c['code']),
          groupCount: _i(c['group_count']),
          students: [for (final s in _l(c['students'])) _student(s)],
        ),
    ];

    tasks = [
      for (final t in _l(j['tasks']))
        TaskItem(
          id: _s(t['id']),
          courseId: _s(t['course_id']),
          title: _s(t['title']),
          deadline: DateTime.parse(_s(t['deadline'])),
          note: _s(t['note']),
          drawId: t['draw_id'] == null ? null : _s(t['draw_id']),
          groups: [
            for (final g in _l(t['groups']))
              GroupStatus(
                _s(g['name']),
                _i(g['size']),
                accepted: g['accepted'] == true,
                acceptedAt: g['accepted_at'] == null ? null : _ms(g['accepted_at']),
              ),
          ],
        ),
    ];

    gachaHistory = [
      for (final h in _l(j['gacha_history']))
        GachaEntry(
          id: _s(h['id']),
          courseId: _s(h['course_id']),
          courseName: _s(h['course_name']),
          date: _ms(h['date']),
          gacha: h['gacha'] == true,
          locked: h['locked'] == true,
          meta: {
            for (final m in _l(h['meta']))
              _i(m['idx']): GroupMeta(
                title: m['title'] == null ? null : _s(m['title']),
                leaderNim: m['leader_nim'] == null ? null : _s(m['leader_nim']),
              ),
          },
          groupCount: _i(h['group_count']),
          studentCount: _i(h['student_count']),
          groups: h['groups'] == null
              ? null
              : [
                  for (final g in _l(h['groups']))
                    DrawGroup(_s(g['name']),
                        [for (final m in _l(g['members'])) _student(m)]),
                ],
          roster: [
            for (final g in _l(h['roster']))
              DrawGroup(_s(g['name']),
                  [for (final m in _l(g['members'])) _student(m)]),
          ],
        ),
    ];

    myGroups = [
      for (final g in _l(j['my_groups']))
        MyGroupRecord(
          courseId: _s(g['course_id']),
          groupName: _s(g['group_name']),
          memberCount: _i(g['member_count']),
          date: _ms(g['date']),
          gacha: g['gacha'] == true,
          fromSession: g['from_session'] == true,
          drawId: g['draw_id'] == null ? null : _s(g['draw_id']),
          title: g['title'] == null ? null : _s(g['title']),
          leaderNim: g['leader_nim'] == null ? null : _s(g['leader_nim']),
          members: [for (final m in _l(g['members'])) _student(m)],
        ),
    ];

    attendance = {};
    for (final r in _l(j['attendance'])) {
      attendance
          .putIfAbsent(_s(r['course_id']), () => {})
          .putIfAbsent(_s(r['day']), () => {})[_s(r['nim'])] =
          _presenceOf(_s(r['status']));
    }

    final s = j['session'];
    if (s is Map) {
      final m = Map<String, dynamic>.from(s);
      session = JoinSession(
        id: _s(m['id']),
        pin: _s(m['pin']),
        courseId: _s(m['course_id']),
        endsAt: _ms(m['ends_at']),
        pinVerified: m['pin_verified'] == true,
        myGroup: m['my_group'] == null ? null : _i(m['my_group']),
        groups: [
          for (final g in _l(m['groups']))
            JoinGroupInfo(_s(g['name']), _i(g['capacity']), _i(g['count'])),
        ],
      );
    } else {
      session = null;
    }

    groupLinks
      ..clear()
      ..addAll({
        if (j['group_links'] is Map)
          for (final e in (j['group_links'] as Map).entries)
            _s(e.key): _s(e.value),
      });

    final n = now;
    notifs = [
      for (final x in _l(j['notifications']))
        Notif(_tone(_s(x['tone'])), _s(x['tag']), _s(x['title']),
            _s(x['subtitle']), _rel(_ms(x['created_at']), n)),
    ];
    hasUnread = j['unread'] == true;
  }

  Future<String?> _guard(Future<void> Function() f) async {
    try {
      await f();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  // ---------------------------------------------------------------- tema & server
  /// Gelap dari 18.30 sampai 04.59 (malam), terang di luar itu. Tidak ada pengaturan manual.
  static bool isNightAt(DateTime d) {
    final m = d.hour * 60 + d.minute;
    return m >= 1110 || m < 300;
  }

  SkyMode skyMode = SkyMode.otomatis;
  late bool _night = _nightFor(DateTime.now());
  late ThemeMode themeMode = _night ? ThemeMode.dark : ThemeMode.light;
  bool get isDark => themeMode == ThemeMode.dark;

  bool _nightFor(DateTime n) => switch (skyMode) {
        SkyMode.otomatis => isNightAt(n),
        SkyMode.malam => true,
        _ => false,
      };

  /// Menit (0..1440) yang dipakai untuk langit, sapaan, dan tema. Mode manual memakai
  /// waktu perwakilan: pagi 07.30, siang 12.30, sore 16.45, malam 21.30.
  double skyMinutes(DateTime n) => switch (skyMode) {
        SkyMode.otomatis => n.hour * 60 + n.minute + n.second / 60.0,
        SkyMode.pagi => 450,
        SkyMode.siang => 750,
        SkyMode.sore => 1005,
        SkyMode.malam => 1290,
      };

  void setSkyMode(SkyMode m) {
    skyMode = m;
    _prefs?.setString('sky_mode', m.name);
    _night = _nightFor(now);
    themeMode = _night ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  void setApiBase(String url) {
    api.baseUrl = url.trim();
    _prefs?.setString('api_base', api.baseUrl);
    notifyListeners();
  }

  // ---------------------------------------------------------------- akun
  Account? user;
  Role? get role => user?.role;

  Future<void> _startSession(Map<String, dynamic> j) async {
    api.token = _s(j['token']);
    await _prefs?.setString('token', api.token!);
    _lastSig = '';
    offline = false;
    await refresh();
    _startPoll();
  }

  Future<String?> login(String email, String password) => _guard(() async {
        final j = await api
            .post('/login', {'email': email.trim(), 'password': password});
        await _startSession(j);
      });

  Future<String?> register({
    required String name,
    required String email,
    required String password,
    required Role role,
    String nim = '',
  }) =>
      _guard(() async {
        final j = await api.post('/register', {
          'name': name.trim(),
          'email': email.trim(),
          'password': password,
          'role': role == Role.dosen ? 'dosen' : 'mahasiswa',
          'nim': nim.trim(),
        });
        pendingRecoveryCode =
            j['recovery_code'] == null ? null : _s(j['recovery_code']);
        await _startSession(j);
      });

  /// Kode pemulihan baru yang belum ditampilkan ke dosen (daftar, pemulihan, atau buat ulang).
  /// Layar yang menampilkannya mengosongkan nilai ini setelah dosen menyimpannya.
  String? pendingRecoveryCode;

  /// Dosen lupa password: masuk lagi dengan kode pemulihan, sekaligus menetapkan password baru.
  Future<String?> recoverDosen({
    required String email,
    required String code,
    required String newPassword,
  }) =>
      _guard(() async {
        final j = await api.post('/auth/recover', {
          'email': email.trim().toLowerCase(),
          'code': code.trim(),
          'new_password': newPassword,
        });
        pendingRecoveryCode =
            j['recovery_code'] == null ? null : _s(j['recovery_code']);
        await _startSession(j);
      });

  /// Membuat kode pemulihan baru (kode lama langsung tidak berlaku). Wajib konfirmasi password.
  Future<String?> regenerateRecovery(String password) => _guard(() async {
        final j = await api.post('/account/recovery', {'password': password});
        pendingRecoveryCode = _s(j['recovery_code']);
        _lastSig = '';
        await refresh();
      });

  /// Keluar dari perangkat ini saja; perangkat lain tetap masuk.
  void logout() {
    if (api.token != null) {
      // header dibuat sebelum token dihapus; kegagalan jaringan tidak menghalangi keluar
      unawaited(api.post('/logout').then((_) {}, onError: (_) {}));
    }
    _clearSession();
  }

  void _clearSession() {
    _poll?.cancel();
    unawaited(_reminders.cancelAll());
    api.token = null;
    _prefs?.remove('token');
    _lastSig = '';
    user = null;
    courses = [];
    tasks = [];
    gachaHistory = [];
    myGroups = [];
    session = null;
    groupLinks.clear();
    attendance = {};
    notifs = [];
    hasUnread = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------- mata kuliah
  List<Course> courses = [];
  List<String> get myCourseIds => [for (final c in courses) c.id];

  Course courseById(String id) => courses.firstWhere((c) => c.id == id);

  /// Aman dipakai layar yang bisa terbuka saat mata kuliahnya dihapus dosen.
  Course? courseOrNull(String id) {
    for (final c in courses) {
      if (c.id == id) return c;
    }
    return null;
  }

  TaskItem? taskOrNull(String id) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  List<Course> get dosenCourses => user?.role == Role.dosen ? courses : [];
  List<Course> get myCourses => user?.role == Role.mahasiswa ? courses : [];

  List<String> lastAdded = [];

  /// Mahasiswa masuk ke kelas lewat kode unik dosen.
  Future<String?> addCourseByCode(String raw) => _guard(() async {
        final j = await api.post('/enroll', {'code': raw.trim().toUpperCase()});
        lastAdded = [for (final e in (j['added'] as List? ?? [])) _s(e)];
        await refresh();
      });

  Future<String?> addDosenCourse(String name) => _guard(() async {
        await api.post('/courses', {'name': name.trim()});
        await refresh();
      });

  /// Ubah nama dan/atau buat ulang kode mata kuliah.
  Future<String?> updateCourse(String id,
          {required String name, bool regenerateCode = false}) =>
      _guard(() async {
        await api.post('/courses/$id/update',
            {'name': name.trim(), 'regenerate_code': regenerateCode});
        _lastSig = '';
        await refresh();
      });

  /// Hapus mata kuliah beserta tugas, pembagian, dan pendaftarannya.
  Future<String?> deleteCourse(String id) => _guard(() async {
        await api.post('/courses/$id/delete');
        _lastSig = '';
        await refresh();
      });

  // ---------------------------------------------------------------- tugas
  List<TaskItem> tasks = [];

  List<TaskItem> tasksFor(String courseId) {
    final l = tasks.where((t) => t.courseId == courseId).toList();
    l.sort((a, b) => a.deadline.compareTo(b.deadline));
    return l;
  }

  /// Kelompokku untuk tugas ini: diambil dari pembagian yang dipilih tugas itu
  /// (bukan sekadar pembagian terbaru), jadi 2 tugas bisa punya 2 kelompok berbeda.
  MyGroupRecord? myRecordForTask(TaskItem t) {
    if (t.drawId == null) return null;
    for (final g in myGroups) {
      if (g.courseId == t.courseId && g.drawId == t.drawId) return g;
    }
    return null;
  }

  int? myGroupIndexForTask(TaskItem t) {
    if (t.drawId == null) return t.groups.isEmpty ? null : 0; // seluruh kelas
    final r = myRecordForTask(t);
    final n = r == null ? null : int.tryParse(r.groupName.split(' ').last);
    return n == null ? null : n - 1;
  }

  /// Nama kelompokku untuk tugas ini, atau null kalau aku belum masuk kelompok di pembagian itu.
  String? myGroupNameForTask(TaskItem t) =>
      t.drawId == null ? 'Seluruh kelas' : myRecordForTask(t)?.displayName;

  bool acceptedForMe(TaskItem t) {
    final i = myGroupIndexForTask(t);
    if (i == null || i >= t.groups.length) return false;
    return t.groups[i].accepted;
  }

  DateTime? acceptedAtForMe(TaskItem t) {
    final i = myGroupIndexForTask(t);
    if (i == null || i >= t.groups.length) return null;
    return t.groups[i].acceptedAt;
  }

  /// Pembagian milik dosen (riwayat) untuk sebuah mata kuliah, terbaru dulu.
  List<GachaEntry> drawsFor(String courseId) =>
      [for (final e in gachaHistory) if (e.courseId == courseId && e.id != null) e];

  GachaEntry? drawOrNull(String? id) {
    if (id == null) return null;
    for (final e in gachaHistory) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Terima / batalkan satu kelompok. Tampilan langsung berubah, lalu disimpan ke server.
  Future<void> setAccepted(TaskItem t, int gi, bool v) async {
    final g = t.groups[gi];
    g.accepted = v;
    g.acceptedAt = v ? now : null;
    notifyListeners();
    try {
      await api.post('/tasks/${t.id}/accept', {'group_index': gi, 'accepted': v});
    } on ApiException {
      // gagal: kembalikan ke data server
    }
    await _quietRefresh();
  }

  Future<void> acceptAll(TaskItem t) async {
    for (final g in t.groups) {
      if (!g.accepted) {
        g.accepted = true;
        g.acceptedAt = now;
      }
    }
    notifyListeners();
    try {
      await api.post('/tasks/${t.id}/accept-all');
    } on ApiException {
      // diabaikan, refresh mengembalikan data server
    }
    await _quietRefresh();
  }

  Future<void> _quietRefresh() async {
    try {
      _lastSig = '';
      await refresh();
    } on ApiException {
      // biarkan polling berikutnya yang mencoba lagi
    }
  }

  Future<String?> updateTask(String id,
          {required String title,
          required DateTime deadline,
          required String note,
          required String? drawId}) =>
      _guard(() async {
        await api.post('/tasks/$id/update', {
          'title': title.trim(),
          'deadline': _isoLocal(deadline),
          'note': note.trim(),
          'draw_id': drawId,
        });
        _lastSig = '';
        await refresh();
      });

  Future<String?> deleteTask(String id) => _guard(() async {
        await api.post('/tasks/$id/delete');
        _lastSig = '';
        await refresh();
      });

  /// Simpan tugas baru, atau ubah deadline kalau nama tugas sudah ada.
  Future<String?> saveTask({
    required String courseId,
    required String title,
    required DateTime deadline,
    required String note,
    String? drawId,
  }) =>
      _guard(() async {
        await api.post('/tasks', {
          'course_id': courseId,
          'title': title.trim(),
          'deadline': _isoLocal(deadline),
          'note': note.trim(),
          'draw_id': drawId,
        });
        await refresh();
      });

  // ---------------------------------------------------------------- gacha & histori
  List<GachaEntry> gachaHistory = [];

  List<GachaEntry> get dosenHistory => gachaHistory;

  Future<String?> addGachaEntry(GachaEntry e) => _guard(() async {
        final j = await api.post('/gacha', {
          'course_id': e.courseId,
          'groups': [
            for (final g in e.groups ?? <DrawGroup>[])
              {
                'name': g.name,
                'members': [for (final m in g.members) m.nim],
              },
          ],
        });
        e.id = _s(j['id']);
        await refresh();
      });

  Future<String?> deleteDraw(String id) => _guard(() async {
        await api.post('/draws/$id/delete');
        _lastSig = '';
        await refresh();
      });

  Future<String?> setDrawLocked(GachaEntry e, bool v) => _guard(() async {
        await api.post('/draws/${e.id}/lock', {'locked': v});
        e.locked = v;
        _lastSig = '';
        await refresh();
      });

  /// Beri nama kustom dan/atau tunjuk ketua. String kosong = hapus.
  Future<String?> setGroupMeta(GachaEntry e, int idx,
          {String? title, String? leaderNim}) =>
      _guard(() async {
        final body = <String, dynamic>{'idx': idx};
        if (title != null) body['title'] = title.trim();
        if (leaderNim != null) body['leader_nim'] = leaderNim;
        await api.post('/draws/${e.id}/meta', body);
        final m = e.meta.putIfAbsent(idx, () => GroupMeta());
        if (title != null) m.title = title.trim().isEmpty ? null : title.trim();
        if (leaderNim != null) m.leaderNim = leaderNim.isEmpty ? null : leaderNim;
        _lastSig = '';
        await refresh();
      });

  /// Simpan perubahan susunan (tukar anggota / acak ulang) pada hasil yang sudah tersimpan.
  Future<void> updateGacha(GachaEntry e) async {
    if (e.id == null) return;
    try {
      await api.post('/gacha/${e.id}', {
        'groups': [
          for (final g in e.groups ?? <DrawGroup>[])
            {
              'name': g.name,
              'members': [for (final m in g.members) m.nim],
            },
        ],
      });
      _lastSig = '';
    } on ApiException {
      // diabaikan
    }
  }

  static List<int> sizesFor(int total, int groups) {
    final base = total ~/ groups;
    final extra = total % groups;
    return [for (var i = 0; i < groups; i++) base + (i < extra ? 1 : 0)];
  }

  static List<DrawGroup> buildDraw(List<Student> pool, int groups, {Random? rnd}) {
    final list = [...pool]..shuffle(rnd ?? Random());
    final sizes = sizesFor(list.length, groups);
    final out = <DrawGroup>[];
    var k = 0;
    for (var i = 0; i < groups; i++) {
      out.add(DrawGroup('Kelompok ${i + 1}', list.sublist(k, k + sizes[i])));
      k += sizes[i];
    }
    return out;
  }

  // ---------------------------------------------------------------- kehadiran (dosen)
  /// courseId -> tanggal (yyyy-MM-dd) -> NIM -> status. Yang tidak tercatat dianggap hadir.
  Map<String, Map<String, Map<String, Presence>>> attendance = {};

  static String dayKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

  Presence presenceOf(String courseId, String nim, [DateTime? day]) =>
      attendance[courseId]?[dayKey(day ?? now)]?[nim] ?? Presence.hadir;

  int presenceCount(String courseId, Presence p, [DateTime? day]) =>
      (attendance[courseId]?[dayKey(day ?? now)]?.values ?? const <Presence>[])
          .where((v) => v == p)
          .length;

  /// Total izin dan sakit seorang mahasiswa (180 hari terakhir).
  ({int izin, int sakit}) attendanceTotals(String courseId, String nim) {
    var izin = 0, sakit = 0;
    for (final day in (attendance[courseId] ?? const {}).values) {
      final p = day[nim];
      if (p == Presence.izin) izin++;
      if (p == Presence.sakit) sakit++;
    }
    return (izin: izin, sakit: sakit);
  }

  /// Daftar tanggal izin/sakit seorang mahasiswa, terbaru dulu.
  List<MapEntry<String, Presence>> attendanceLog(String courseId, String nim) {
    final out = <MapEntry<String, Presence>>[];
    (attendance[courseId] ?? const {}).forEach((day, m) {
      final p = m[nim];
      if (p != null) out.add(MapEntry(day, p));
    });
    out.sort((a, b) => b.key.compareTo(a.key));
    return out;
  }

  /// Ubah status satu mahasiswa. Tampilan langsung berubah, lalu disimpan ke server.
  Future<String?> setPresence(String courseId, Student s, Presence p,
      {DateTime? day}) async {
    final key = dayKey(day ?? now);
    final dayMap =
        attendance.putIfAbsent(courseId, () => {}).putIfAbsent(key, () => {});
    final old = dayMap[s.nim];
    if (p == Presence.hadir) {
      dayMap.remove(s.nim);
    } else {
      dayMap[s.nim] = p;
    }
    notifyListeners();
    _pending++;
    try {
      await api.post('/attendance', {
        'course_id': courseId,
        'day': key,
        'entries': [
          {'nim': s.nim, 'status': p.name},
        ],
      });
      return null;
    } on ApiException catch (e) {
      if (old == null) {
        dayMap.remove(s.nim);
      } else {
        dayMap[s.nim] = old;
      }
      notifyListeners();
      return e.message;
    } finally {
      _pending--;
      _lastSig = '';
    }
  }

  // ---------------------------------------------------------------- kelola mahasiswa & akun
  Future<String?> kickStudent(String courseId, String nim) => _guard(() async {
        await api.post('/courses/$courseId/kick', {'nim': nim});
        _lastSig = '';
        await refresh();
      });

  Future<String?> leaveCourse(String courseId) => _guard(() async {
        await api.post('/courses/$courseId/leave');
        _lastSig = '';
        await refresh();
      });

  Future<({String? password, String? error})> resetStudentPassword(
      String courseId, String nim) async {
    try {
      final j = await api.post('/courses/$courseId/reset-password', {'nim': nim});
      return (password: _s(j['password']), error: null);
    } on ApiException catch (e) {
      return (password: null, error: e.message);
    }
  }

  // ---------------------------------------------------------------- foto profil & sapaan
  /// Alamat lengkap gambar profil dari path relatif milik server.
  String? avatarUrl(String? path) => path == null
      ? null
      : '${api.baseUrl.replaceAll(RegExp(r'/+$'), '')}$path';

  /// Gambar profil dilindungi login, jadi permintaannya membawa token.
  Map<String, String> get imageHeaders =>
      {if (api.token != null) 'Authorization': 'Bearer ${api.token}'};

  Future<String?> setAvatar(List<int> bytes) => _guard(() async {
        await api.post('/account/avatar', {'image': base64Encode(bytes)});
        _lastSig = '';
        await refresh();
      });

  Future<String?> removeAvatar() => _guard(() async {
        await api.post('/account/avatar/delete');
        _lastSig = '';
        await refresh();
      });

  /// Sapaan selamat datang tampil sekali untuk setiap akun mahasiswa.
  bool get needsWelcome =>
      user != null &&
      user!.role == Role.mahasiswa &&
      !(_prefs?.getBool('welcomed_${user!.id}') ?? false);

  Future<void> markWelcomed() async {
    if (user != null) await _prefs?.setBool('welcomed_${user!.id}', true);
  }

  /// Sapaan sesuai jam: pagi, siang, sore, atau malam.
  String get greeting {
    final h = now.hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  /// Lupa kata sandi dari layar login (belum masuk).
  Future<String?> requestPasswordReset(String email) async {
    try {
      await api.post('/auth/forgot', {'email': email.trim().toLowerCase()});
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> changePassword(String oldPw, String newPw) async {
    _pending++;
    try {
      final j = await api.post('/account/password',
          {'old_password': oldPw, 'new_password': newPw});
      api.token = _s(j['token']);
      await _prefs?.setString('token', api.token!);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } finally {
      _pending--;
      _lastSig = '';
    }
  }

  // ---------------------------------------------------------------- kelompok mahasiswa
  List<MyGroupRecord> myGroups = [];

  MyGroupRecord? _recordOf(String courseId, String groupName) {
    for (final r in myGroups) {
      if (r.courseId == courseId && r.groupName == groupName) return r;
    }
    return null;
  }

  /// Nama kelompok yang ditampilkan (nama kustom dari dosen, atau "Kelompok N").
  String groupTitle(String courseId, String groupName) {
    final t = _recordOf(courseId, groupName)?.title;
    return (t != null && t.isNotEmpty) ? t : groupName;
  }

  String? groupLeaderNim(String courseId, String groupName) =>
      _recordOf(courseId, groupName)?.leaderNim;
  final Map<String, String> groupLinks = {};

  List<Student> groupMembers(String courseId, String groupName, int count) {
    for (final r in myGroups) {
      if (r.courseId == courseId && r.groupName == groupName) return r.members;
    }
    return const [];
  }

  Future<void> saveGroupLink(String courseId, String groupName, String link) async {
    groupLinks['$courseId|$groupName'] = link;
    try {
      await api.post('/group-links',
          {'course_id': courseId, 'group_name': groupName, 'link': link});
      _lastSig = '';
    } on ApiException {
      // diabaikan
    }
  }

  // ---------------------------------------------------------------- sesi join (pilih sendiri)
  JoinSession? session;
  bool get pinVerified => session?.pinVerified ?? false;
  bool get sessionActive => session != null && session!.endsAt.isAfter(now);

  Future<({String? pin, String? error})> createSession({
    required Course course,
    required int groupCount,
    required int capacity,
    required DateTime endsAt,
  }) async {
    try {
      final j = await api.post('/sessions', {
        'course_id': course.id,
        'group_count': groupCount,
        'capacity': capacity,
        'ends_at': endsAt.millisecondsSinceEpoch,
      });
      await refresh();
      return (pin: _s(j['pin']), error: null);
    } on ApiException catch (e) {
      return (pin: null, error: e.message);
    }
  }

  Future<String?> verifyPin(String pin) => _guard(() async {
        await api.post('/sessions/verify', {'pin': pin.trim()});
        _lastSig = '';
        await refresh();
      });

  Future<String?> joinGroup(int i) => _guard(() async {
        final s = session;
        if (s == null) throw ApiException('Belum ada sesi join.');
        if (!sessionActive) throw ApiException('Waktu pemilihan sudah berakhir.');
        await api.post('/sessions/join', {'session_id': s.id, 'group_index': i});
        _lastSig = '';
        await refresh();
      });

  // ---------------------------------------------------------------- notifikasi
  List<Notif> notifs = [];
  bool hasUnread = false;

  void markRead() {
    if (!hasUnread) return;
    hasUnread = false;
    notifyListeners();
    _postRead();
  }

  Future<void> _postRead() async {
    try {
      await api.post('/notifications/read');
      _lastSig = '';
    } on ApiException {
      // diabaikan
    }
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
