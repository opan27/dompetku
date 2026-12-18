// Kelompokkan elemen OCR berposisi jadi baris struk.
import 'receipt_models.dart';

/// Satu baris struk: teks gabungan kiri→kanan + confidence OCR terendah.
class ReceiptRow {
  const ReceiptRow(this.text, {this.confidence});

  final String text;

  /// null = tidak diketahui (mis. dari teks polos).
  final double? confidence;

  @override
  String toString() => 'ReceiptRow($text)';
}

class _RowBuild {
  _RowBuild(OcrElement first) {
    add(first);
  }

  final els = <OcrElement>[];
  double _sumY = 0;

  double get centerY => _sumY / els.length;

  void add(OcrElement e) {
    els.add(e);
    _sumY += e.centerY;
  }

  /// Elemen yang bertumpuk secara horizontal pasti baris berbeda
  /// (satu kolom yang sama), walau Y-nya berdekatan.
  bool overlapsX(OcrElement e) => els.any((o) => e.left < o.right && o.left < e.right);
}

double _median(List<double> xs) {
  final s = [...xs]..sort();
  return s[s.length ~/ 2];
}

/// Kelompokkan [elements] per baris berdasarkan posisi Y.
///
/// ML Kit sering memisahkan kolom nama (kiri) dan harga (kanan) jadi blok
/// berbeda dengan Y sedikit beda (foto miring). Elemen masuk ke baris yang
/// titik tengahnya paling dekat bila selisihnya < tinggi baris (median tinggi
/// elemen) dan tidak bertumpuk horizontal dengan isi baris itu.
List<ReceiptRow> groupOcrRows(List<OcrElement> elements) {
  final els = elements.where((e) => e.text.trim().isNotEmpty && e.height > 0).toList();
  if (els.isEmpty) return const [];
  final tolerance = _median([for (final e in els) e.height]);
  els.sort((a, b) {
    final c = a.centerY.compareTo(b.centerY);
    return c != 0 ? c : a.left.compareTo(b.left);
  });

  final rows = <_RowBuild>[];
  for (final e in els) {
    _RowBuild? best;
    var bestDist = double.infinity;
    for (final r in rows) {
      final d = (r.centerY - e.centerY).abs();
      if (d < tolerance && d < bestDist && !r.overlapsX(e)) {
        best = r;
        bestDist = d;
      }
    }
    if (best != null) {
      best.add(e);
    } else {
      rows.add(_RowBuild(e));
    }
  }

  rows.sort((a, b) => a.centerY.compareTo(b.centerY));
  return [
    for (final r in rows) _toRow(r.els..sort((a, b) => a.left.compareTo(b.left))),
  ];
}

ReceiptRow _toRow(List<OcrElement> els) {
  double? conf;
  for (final e in els) {
    final c = e.confidence;
    if (c != null && (conf == null || c < conf)) conf = c;
  }
  return ReceiptRow(els.map((e) => e.text.trim()).join('  '), confidence: conf);
}

/// Teks polos → baris (tiap baris teks = satu baris struk).
List<ReceiptRow> rowsFromText(String text) => [
      for (final l in text.split(RegExp(r'\r?\n')))
        if (l.trim().isNotEmpty) ReceiptRow(l.trim()),
    ];
