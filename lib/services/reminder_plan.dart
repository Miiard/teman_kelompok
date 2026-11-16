import '../screens/mahasiswa/reminder_utils.dart';
import '../state/app_state.dart';
import '../utils/format.dart';

/// Satu pengingat yang akan dijadwalkan di perangkat.
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.when,
    required this.title,
    required this.body,
  });
  final int id;
  final DateTime when;
  final String title;
  final String body;

  @override
  String toString() => '$id@${when.toIso8601String()}|$title|$body';
}

/// Jenis pengingat; dipakai untuk membuat id notifikasi yang stabil.
enum ReminderKind { h3, h24, overdue }

/// Id notifikasi stabil dari id tugas + jenisnya, jadi menjadwalkan ulang tidak menggandakan.
int reminderId(String taskId, ReminderKind kind) {
  final n = int.tryParse(taskId) ?? taskId.hashCode.abs();
  return (n % 400000000) * 4 + kind.index;
}

/// Menyusun daftar pengingat dari data terbaru. Fungsi murni (tanpa plugin) supaya bisa diuji.
///
/// Mahasiswa: H-3 dan 24 jam sebelum deadline, plus satu peringatan saat deadline tiba, untuk tugas
/// yang kelompoknya belum diterima dosen. Dosen: satu pengingat saat deadline tiba kalau masih ada
/// kelompok yang belum diterima. Hanya waktu yang belum lewat yang dijadwalkan. iOS membatasi 64
/// notifikasi terjadwal, jadi hasilnya dipotong ke [limit] yang paling dekat.
List<PlannedReminder> planReminders({
  required Role role,
  required List<TaskItem> tasks,
  required String Function(String courseId) courseName,
  required bool Function(TaskItem t) mahasiswaNeedsReminder,
  required DateTime now,
  int limit = 60,
}) {
  final out = <PlannedReminder>[];
  for (final t in tasks) {
    final name = courseName(t.courseId);
    if (role == Role.mahasiswa) {
      if (!mahasiswaNeedsReminder(t)) continue;
      final due = fmtDateTime(t.deadline);
      void add(ReminderKind k, DateTime when, String title, String body) {
        if (when.isAfter(now)) {
          out.add(PlannedReminder(
              id: reminderId(t.id, k), when: when, title: title, body: body));
        }
      }

      add(ReminderKind.h3, reminderH3Time(t.deadline), 'Deadline 3 hari lagi',
          '${t.title} · $name. Batas: $due.');
      add(ReminderKind.h24, reminder24Time(t.deadline), 'Deadline 24 jam lagi',
          '${t.title} · $name. Batas: $due. Segera kumpulkan ke dosen.');
      add(ReminderKind.overdue, t.deadline, 'Deadline sudah tiba',
          '${t.title} · $name. Cek apakah dosen sudah menerima tugas kelompokmu.');
    } else {
      if (t.groups.isEmpty || t.acceptedCount == t.groups.length) continue;
      if (!t.deadline.isAfter(now)) continue;
      final left = t.groups.length - t.acceptedCount;
      out.add(PlannedReminder(
        id: reminderId(t.id, ReminderKind.overdue),
        when: t.deadline,
        title: 'Deadline tugas tiba',
        body: '${t.title} · $name. Saat ini $left kelompok belum diterima.',
      ));
    }
  }
  out.sort((a, b) => a.when.compareTo(b.when));
  return out.length > limit ? out.sublist(0, limit) : out;
}
