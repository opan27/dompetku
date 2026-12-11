// Kontrak listener notifikasi ↔ data-layer — PRD §7.1, T-33.
import '../../data/database.dart' show TxType;

export '../../data/database.dart' show TxType;

/// Notifikasi mentah dari aplikasi yang dipilih user (Android).
class RawNotif {
  const RawNotif({
    required this.packageName,
    required this.title,
    required this.body,
    required this.postedAt,
    this.key,
    this.queueId,
  });

  /// Dari map hasil `peekQueue` (MethodChannel). Key kosong → null.
  factory RawNotif.fromMap(Map<Object?, Object?> m) {
    final key = m['key'] as String?;
    return RawNotif(
      packageName: m['packageName'] as String? ?? '',
      title: m['title'] as String? ?? '',
      body: m['body'] as String? ?? '',
      postedAt: DateTime.fromMillisecondsSinceEpoch((m['postedAt'] as num?)?.toInt() ?? 0),
      key: key == null || key.isEmpty ? null : key,
      queueId: (m['id'] as num?)?.toInt(),
    );
  }

  final String packageName;
  final String title;

  /// Isi panjang (EXTRA_BIG_TEXT) kalau ada, selain itu EXTRA_TEXT.
  final String body;
  final DateTime postedAt;

  /// `StatusBarNotification.key` Android (opsional) — boleh dipakai bantu
  /// dedupe; notifikasi yang di-update bisa punya key sama dengan isi beda.
  final String? key;

  /// Id entri di antrean native; dipakai untuk `ackQueue` setelah tersimpan.
  final int? queueId;

  @override
  String toString() => 'RawNotif($packageName, "$title", "$body", $postedAt)';
}

/// Hasil baca notifikasi. [type] hanya [TxType.expense] atau [TxType.income].
class ParsedNotif {
  const ParsedNotif({required this.type, required this.amount, this.counterparty});

  final TxType type;

  /// Rupiah, selalu > 0.
  final int amount;

  /// Lawan transaksi (nama toko/pengirim/penerima); null kalau tidak ketemu.
  final String? counterparty;

  @override
  bool operator ==(Object other) =>
      other is ParsedNotif && other.type == type && other.amount == amount && other.counterparty == counterparty;

  @override
  int get hashCode => Object.hash(type, amount, counterparty);

  @override
  String toString() => 'ParsedNotif($type, $amount, $counterparty)';
}

/// Aplikasi terpasang yang punya ikon peluncur.
class InstalledApp {
  const InstalledApp({required this.packageName, required this.label});

  factory InstalledApp.fromMap(Map<Object?, Object?> m) =>
      InstalledApp(packageName: m['packageName'] as String, label: m['label'] as String? ?? m['packageName'] as String);

  final String packageName;
  final String label;
}
