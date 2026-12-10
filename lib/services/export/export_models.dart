// Model polos untuk export (tanpa ketergantungan ke Drift) — T-35.

/// Label jenis transaksi di file export.
abstract final class ExportType {
  static const expense = 'Keluar';
  static const income = 'Masuk';
  static const transfer = 'Transfer';
}

/// Satu baris transaksi. Uang = int rupiah (selalu positif).
class ExportRow {
  const ExportRow({
    required this.date,
    required this.type,
    required this.category,
    required this.wallet,
    this.toWallet,
    required this.amount,
    this.note = '',
    this.source = 'manual',
  });

  final DateTime date;

  /// [ExportType.expense] / [ExportType.income] / [ExportType.transfer].
  final String type;

  /// Nama kategori; kosong untuk transfer.
  final String category;
  final String wallet;

  /// Dompet tujuan (transfer saja).
  final String? toWallet;
  final int amount;
  final String note;

  /// `manual` / `AUTO` / `OCR`.
  final String source;
}

class ExportRequest {
  const ExportRequest({required this.from, required this.to, required this.rows});

  /// Rentang tanggal (inklusif, jam diabaikan) — untuk judul & nama file.
  final DateTime from;
  final DateTime to;
  final List<ExportRow> rows;
}

/// Ringkasan satu kategori (transfer tidak dihitung).
class CategorySummary {
  const CategorySummary(this.category, {required this.expense, required this.income});

  final String category;
  final int expense;
  final int income;

  @override
  bool operator ==(Object other) =>
      other is CategorySummary && other.category == category && other.expense == expense && other.income == income;

  @override
  int get hashCode => Object.hash(category, expense, income);

  @override
  String toString() => 'CategorySummary($category, keluar $expense, masuk $income)';
}
