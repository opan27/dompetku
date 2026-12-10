// Perencana pengingat jatuh tempo (fungsi murni, tanpa plugin) — PRD §7.
import '../../core/utils/format.dart';

/// Jenis tagihan yang diingatkan.
enum DueKind { bill, debt, paylater }

/// Satu hal yang punya jatuh tempo. Dibangun pemanggil dari tabel
/// `recurring_bills`, `debts`, dan dompet paylater yang masih berutang.
class DueItem {
  const DueItem({
    required this.key,
    required this.title,
    required this.amount,
    required this.dueDate,
    required this.kind,
  });

  /// Kunci stabil, mis. `bill:12`, `debt:5`, `paylater:3`. Dipakai untuk id
  /// notifikasi, jadi jangan berubah antar sinkronisasi.
  final String key;

  /// Nama yang tampil, mis. "Listrik", "Utang ke Budi", "SPayLater".
  final String title;

  /// Nominal rupiah (int).
  final int amount;

  /// Tanggal jatuh tempo (jam diabaikan).
  final DateTime dueDate;

  final DueKind kind;
}

/// Notifikasi yang siap dijadwalkan.
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.when,
    required this.title,
    required this.body,
  });

  final int id;

  /// Waktu lokal notifikasi muncul.
  final DateTime when;
  final String title;
  final String body;

  @override
  String toString() => 'PlannedReminder($id, $when, $title, $body)';
}

/// Hari sebelum jatuh tempo yang diingatkan: H-3 dan hari H.
const reminderOffsets = [3, 0];

/// Rencanakan pengingat H-3 dan hari H pukul [hour]:00 waktu lokal untuk
/// setiap [items]. Waktu yang sudah lewat (≤ [now]) dibuang. Hasil urut waktu.
List<PlannedReminder> planReminders(List<DueItem> items, DateTime now, {int hour = 9}) {
  final out = <PlannedReminder>[];
  for (final item in items) {
    final d = item.dueDate;
    for (final offset in reminderOffsets) {
      // Konstruktor DateTime menormalkan hari negatif lintas bulan/tahun
      // (mis. 1 Mar − 3 hari = 26 Feb / 27 Feb di tahun kabisat).
      final when = DateTime(d.year, d.month, d.day - offset, hour);
      if (!when.isAfter(now)) continue;
      final text = _texts(item, offset);
      out.add(PlannedReminder(
        id: reminderId(item.key, offset),
        when: when,
        title: text.$1,
        body: text.$2,
      ));
    }
  }
  out.sort((a, b) => a.when.compareTo(b.when));
  return out;
}

/// Jatuh tempo bulanan berikutnya untuk tanggal [day] (1–31) mulai hari
/// [from] (termasuk hari itu). Tanggal yang tidak ada di bulan itu dijepit ke
/// hari terakhir bulan (31 → 28/29 Feb, 30 Apr).
DateTime nextMonthlyDueDate(int day, DateTime from) {
  final today = DateTime(from.year, from.month, from.day);
  final thisMonth = _clampedDate(from.year, from.month, day);
  if (!thisMonth.isBefore(today)) return thisMonth;
  return _clampedDate(from.year, from.month + 1, day);
}

DateTime _clampedDate(int year, int month, int day) {
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > lastDay ? lastDay : day);
}

/// Id notifikasi stabil (31-bit positif) dari kunci + offset hari.
/// FNV-1a 32-bit — tidak bergantung `String.hashCode` yang tidak dijamin
/// sama antar versi Dart.
int reminderId(String key, int offset) {
  var h = 0x811c9dc5;
  for (final c in '$key|$offset'.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h & 0x7fffffff;
}

const _bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

String _tgl(DateTime d) => '${d.day} ${_bulan[d.month - 1]}';

(String, String) _texts(DueItem item, int offset) {
  final n = rupiah(item.amount);
  final t = item.title;
  final tgl = _tgl(item.dueDate);
  final today = offset == 0;
  return switch (item.kind) {
    DueKind.bill => today
        ? ('Hari ini bayar $t', 'Tagihan $n jatuh tempo hari ini. Jangan sampai telat ya!')
        : ('$t jatuh tempo $offset hari lagi', 'Tagihan $n, tanggal $tgl. Siapin dananya ya!'),
    DueKind.debt => today
        ? ('$t jatuh tempo hari ini', 'Sisa $n. Yuk diberesin hari ini!')
        : ('$t jatuh tempo $offset hari lagi', 'Sisa $n, tanggal $tgl. Jangan lupa ya!'),
    DueKind.paylater => today
        ? ('Hari ini bayar tagihan $t', 'Utang $n jatuh tempo hari ini. Bayar sekarang biar nggak kena denda!')
        : ('Tagihan $t $offset hari lagi', 'Utang $n, jatuh tempo $tgl. Siapin dananya biar nggak kena denda!'),
  };
}
