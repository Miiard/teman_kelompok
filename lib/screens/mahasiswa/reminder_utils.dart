/// Aturan pengingat tugas kelompok (sesuai mockup):
/// pengingat H-3 dan 24 jam sebelum deadline, peringatan telat setelah deadline,
/// semuanya berhenti begitu dosen menerima tugas kelompok.
const Duration kReminderH3 = Duration(hours: 72);
const Duration kReminder24 = Duration(hours: 24);

DateTime reminderH3Time(DateTime deadline) => deadline.subtract(kReminderH3);
DateTime reminder24Time(DateTime deadline) => deadline.subtract(kReminder24);

String reminderSummary(DateTime now, DateTime deadline) {
  if (now.isAfter(deadline)) return 'Lewat deadline · dosen belum menerima';
  if (now.isBefore(reminderH3Time(deadline))) {
    return 'Pengingat H-3 dan 24 jam dijadwalkan';
  }
  if (now.isBefore(reminder24Time(deadline))) {
    return 'Pengingat H-3 terkirim · 24 jam menyusul';
  }
  return 'Pengingat H-3 dan 24 jam terkirim';
}
