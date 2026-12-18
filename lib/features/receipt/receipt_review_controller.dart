// Logika layar Review Struk (spec scan struk §2–4): draft struk yang bisa
// diedit, pilihan selisih total, dan simpan lewat receiptRepositoryProvider.
// Widget hanya membaca state ini & memanggil aksinya.
import 'package:flutter/foundation.dart' show debugPrint, immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/format.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../services/ocr/receipt_scanner.dart' show ReceiptScanResult, ScannedReceipt;

/// Pesan kalau gagal simpan karena error tak terduga.
const reviewUnknownError = 'Waduh, struknya gagal disimpan. Coba lagi ya.';

/// Pilihan user saat TOTAL struk beda dengan hitungan item.
enum DiffChoice {
  /// Selisih masuk ke baris penyesuaian.
  receipt,

  /// Pakai hitungan item apa adanya (penyesuaian 0).
  items,
}

/// Kunci [receiptReviewControllerProvider]: hasil scan baru ([scanned]) atau
/// struk tersimpan yang diubah ([receiptId]).
@immutable
class ReviewArgs {
  /// [defaultWalletId] = dompet asal layar Catat, dipakai kalau metode bayar
  /// struk tidak cocok dengan dompet mana pun.
  const ReviewArgs.scanned(ScannedReceipt this.scanned, {this.defaultWalletId}) : receiptId = null;
  const ReviewArgs.edit(int this.receiptId)
      : scanned = null,
        defaultWalletId = null;

  final ScannedReceipt? scanned;
  final int? receiptId;
  final int? defaultWalletId;

  bool get isEdit => receiptId != null;

  @override
  bool operator ==(Object other) =>
      other is ReviewArgs &&
      identical(other.scanned, scanned) &&
      other.receiptId == receiptId &&
      other.defaultWalletId == defaultWalletId;

  @override
  int get hashCode => Object.hash(identityHashCode(scanned), receiptId, defaultWalletId);
}

@immutable
class ReviewState {
  const ReviewState({
    required this.draft,
    required this.keys,
    required this.preview,
    this.choice,
    this.hasTime = true,
    this.saving = false,
    this.dirty = false,
    this.notFound = false,
    this.scannedCount = 0,
  });

  /// Draft saat ini. Jangan diubah langsung dari widget (pakai aksi controller).
  final ReceiptDraft draft;

  /// Kunci stabil per item (sejajar dengan `draft.items`) untuk widget.
  final List<int> keys;
  final ReceiptPreview preview;
  final DiffChoice? choice;

  /// Jam ikut terbaca/diisi (kalau tidak, hanya tanggal yang ditampilkan).
  final bool hasTime;
  final bool saving;

  /// Sudah ada yang diubah user (keluar → konfirmasi buang).
  final bool dirty;

  /// Mode ubah tapi struknya sudah tidak ada.
  final bool notFound;

  /// Jumlah item hasil scan (untuk judul "N item terbaca").
  final int scannedCount;

  bool get isEdit => draft.id != null;
  ReceiptTotals get totals => preview.totals;

  /// `receiptTotal − computed`; 0 kalau TOTAL struk tidak terbaca.
  int get difference => totals.differenceFrom(draft.receiptTotal);
  bool get hasDifference => difference != 0;

  /// Ada selisih yang belum dipilih → Simpan diblokir.
  bool get needsChoice => hasDifference && choice == null;
  bool get hasIncluded => draft.items.any((i) => i.included);

  bool get canSave => !saving && !needsChoice && hasIncluded && totals.totalRecorded > 0 && draft.walletId > 0;

  ReviewState copyWith({
    ReceiptDraft? draft,
    List<int>? keys,
    ReceiptPreview? preview,
    Object? choice = _keep,
    bool? hasTime,
    bool? saving,
    bool? dirty,
  }) =>
      ReviewState(
        draft: draft ?? this.draft,
        keys: keys ?? this.keys,
        preview: preview ?? this.preview,
        choice: identical(choice, _keep) ? this.choice : choice as DiffChoice?,
        hasTime: hasTime ?? this.hasTime,
        saving: saving ?? this.saving,
        dirty: dirty ?? this.dirty,
        notFound: notFound,
        scannedCount: scannedCount,
      );
}

const Object _keep = Object();

/// Hasil [ReceiptReviewController.save]: id struk, atau pesan error.
typedef ReviewSaveResult = ({int? id, String? error});

/// Isian sheet "Ubah info struk".
typedef ReceiptInfo = ({
  String merchant,
  DateTime purchasedAt,
  bool hasTime,
  String? paymentMethod,
  int discount,
  bool taxIncluded,
  int tax,
  int? receiptTotal,
});

/// Struk tersimpan dianggap punya jam kalau waktunya bukan tepat tengah
/// malam. Tabel struk tidak menyimpan penanda "jam terbaca", jadi struk
/// tanpa jam disimpan di 00.00 (lihat [ReceiptReviewController.save]);
/// konsekuensinya belanja tepat pukul 00.00 tampil tanpa jam.
bool receiptHasTime(DateTime at) {
  final l = at.toLocal();
  return l.hour != 0 || l.minute != 0;
}

final receiptReviewControllerProvider =
    AsyncNotifierProvider.autoDispose.family<ReceiptReviewController, ReviewState, ReviewArgs>(
        ReceiptReviewController.new);

class ReceiptReviewController extends AutoDisposeFamilyAsyncNotifier<ReviewState, ReviewArgs> {
  ReceiptRepository get _repo => ref.read(receiptRepositoryProvider);
  int _nextKey = 0;

  @override
  Future<ReviewState> build(ReviewArgs arg) async {
    final id = arg.receiptId;
    if (id != null) {
      final draft = await _repo.loadDraft(id);
      if (draft == null) {
        final empty = ReceiptDraft(purchasedAt: ref.read(clockProvider)(), walletId: 0, items: []);
        return ReviewState(draft: empty, keys: const [], preview: _repo.preview(empty), notFound: true);
      }
      final diff = draft.totals.differenceFrom(draft.receiptTotal);
      final choice = draft.adjustment != 0 ? DiffChoice.receipt : (diff != 0 ? DiffChoice.items : null);
      return ReviewState(
        draft: draft,
        keys: [for (final _ in draft.items) _nextKey++],
        preview: _repo.preview(draft),
        choice: choice,
        hasTime: receiptHasTime(draft.purchasedAt),
        scannedCount: draft.items.length,
      );
    }
    return _fromScan(arg.scanned!, arg.defaultWalletId);
  }

  Future<ReviewState> _fromScan(ScannedReceipt scanned, int? defaultWalletId) async {
    final p = scanned.parsed;
    final cats = await _repo.suggestCategories([for (final i in p.items) i.name]);
    final walletId = await _repo.suggestWallet(p.paymentMethod, defaultWalletId: defaultWalletId) ?? 0;
    final draft = ReceiptDraft(
      merchant: p.merchant ?? '',
      purchasedAt: p.purchasedAt ?? ref.read(clockProvider)(),
      walletId: walletId,
      paymentMethod: p.paymentMethod,
      items: [
        for (var n = 0; n < p.items.length; n++)
          ReceiptItemDraft(
            name: p.items[n].name,
            qty: p.items[n].qty,
            unitPrice: p.items[n].unitPrice,
            lineTotal: p.items[n].lineTotal,
            categoryId: cats[n],
            lowConfidence: p.items[n].lowConfidence,
          ),
      ],
      discount: p.discount,
      tax: p.tax,
      taxIncluded: p.taxIncluded,
      receiptTotal: p.total,
      photoPath: scanned.photoPath,
      rawText: p.rawText,
    );
    return ReviewState(
      draft: draft,
      keys: [for (final _ in draft.items) _nextKey++],
      preview: _repo.preview(draft),
      hasTime: p.purchasedAt == null || p.hasTime,
      scannedCount: draft.items.length,
    );
  }

  /// Terapkan [change] ke salinan draft. Kalau nominal (hitungan item atau
  /// TOTAL struk) berubah, pilihan selisih di-reset. Penyesuaian dihitung
  /// ulang dari pilihan. [resetChoice] memaksa pilihan selisih di-reset.
  void _edit(void Function(ReceiptDraft d) change, {List<int>? keys, bool? hasTime, bool resetChoice = false}) {
    final s = state.valueOrNull;
    if (s == null || s.saving) return;
    final d = s.draft.copy();
    change(d);
    d.adjustment = 0;
    final before = (s.totals.computed, s.draft.receiptTotal);
    final after = (d.totals.computed, d.receiptTotal);
    final choice = before == after && !resetChoice ? s.choice : null;
    if (choice == DiffChoice.receipt) d.adjustment = d.totals.differenceFrom(d.receiptTotal);
    state = AsyncData(s.copyWith(
      draft: d,
      keys: keys,
      preview: _repo.preview(d),
      choice: choice,
      hasTime: hasTime,
      dirty: true,
    ));
  }

  void toggle(int i) => _edit((d) => d.items[i].included = !d.items[i].included);

  void setName(int i, String name) => _edit((d) => d.items[i]
    ..name = name
    ..lowConfidence = false);

  /// Ubah total baris item; harga satuan ikut (dibulatkan) supaya "qty × harga" tetap masuk akal.
  void setAmount(int i, int amount) => _edit((d) {
        final it = d.items[i];
        it
          ..lineTotal = amount
          ..unitPrice = it.qty > 1 ? roundDiv(amount, it.qty) : amount
          ..lowConfidence = false;
      });

  void setCategory(int i, int categoryId) => _edit((d) => d.items[i].categoryId = categoryId);

  /// Ganti kategori item ke kategori pengeluaran berikutnya (urutan daftar).
  void cycleCategory(int i, List<Category> expense) {
    if (expense.isEmpty) return;
    final current = state.valueOrNull?.draft.items[i].categoryId;
    final at = expense.indexWhere((c) => c.id == current);
    setCategory(i, expense[(at + 1) % expense.length].id);
  }

  /// [name] kosong/null = untuk Saya.
  void setPerson(int i, String? name) {
    final t = name?.trim();
    _edit((d) => d.items[i].personName = (t == null || t.isEmpty) ? null : t);
  }

  /// Tambah item kosong (kategori bawaan dari saran).
  Future<void> addItem() async {
    final cat = await _repo.suggestCategory('');
    final s = state.valueOrNull;
    if (s == null) return;
    _edit(
      (d) => d.items.add(ReceiptItemDraft(name: '', unitPrice: 0, lineTotal: 0, categoryId: cat)),
      keys: [...s.keys, _nextKey++],
    );
  }

  void setWallet(int walletId) => _edit((d) => d.walletId = walletId);

  /// Terapkan isian sheet info. Sakelar "PPN sudah termasuk" yang berubah
  /// selalu mereset pilihan selisih (dasar hitungannya ganti).
  void setInfo(ReceiptInfo info) {
    final taxChanged = state.valueOrNull?.draft.taxIncluded != info.taxIncluded;
    _edit(
      (d) => d
        ..merchant = info.merchant.trim()
        ..purchasedAt = info.purchasedAt
        ..paymentMethod = _blankToNull(info.paymentMethod)?.toUpperCase()
        ..discount = info.discount
        ..taxIncluded = info.taxIncluded
        ..tax = info.tax
        ..receiptTotal = info.receiptTotal,
      hasTime: info.hasTime,
      resetChoice: taxChanged,
    );
  }

  void choose(DiffChoice choice) {
    final s = state.valueOrNull;
    if (s == null || s.saving || !s.hasDifference) return;
    final d = s.draft.copy()..adjustment = choice == DiffChoice.receipt ? s.difference : 0;
    state = AsyncData(s.copyWith(draft: d, preview: _repo.preview(d), choice: choice, dirty: true));
  }

  /// Simpan struk (mode ubah = ganti transaksi lama). Item tak bernama yang
  /// tidak dicentang dibuang dulu.
  Future<ReviewSaveResult> save() async {
    final s = state.valueOrNull;
    if (s == null || !s.canSave) return (id: null, error: null);
    final d = s.draft.copy()..items.removeWhere((i) => !i.included && i.name.trim().isEmpty);
    // Tanpa jam → simpan di 00.00 supaya [receiptHasTime] tetap jujur.
    if (!s.hasTime) d.purchasedAt = DateTime(d.purchasedAt.year, d.purchasedAt.month, d.purchasedAt.day);
    state = AsyncData(s.copyWith(saving: true));
    try {
      final id = await _repo.saveReceipt(d, replaceReceiptId: d.id);
      return (id: id, error: null);
    } on DataException catch (e) {
      return (id: null, error: e.message);
    } catch (e) {
      debugPrint('Simpan struk gagal: $e');
      return (id: null, error: reviewUnknownError);
    } finally {
      final now = state.valueOrNull;
      if (now != null) state = AsyncData(now.copyWith(saving: false));
    }
  }

  /// Isian mode cepat "Cuma catat total aja": TOTAL struk (atau hitungan
  /// item kalau tidak terbaca) + nama toko.
  ReceiptScanResult quickResult() {
    final s = state.valueOrNull;
    if (s == null) return const ReceiptScanResult(rawText: '');
    final d = s.draft;
    final computed = s.totals.computed;
    final total = d.receiptTotal ?? (computed > 0 ? computed : null);
    return ReceiptScanResult(
      total: total,
      merchant: d.merchant.trim().isEmpty ? null : d.merchant.trim(),
      rawText: d.rawText,
    );
  }

  static String? _blankToNull(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }
}

/// Ringkasan "Jadi N transaksi per kategori + piutang Andi Rp X".
String reviewSummary(ReviewState s) {
  if (!s.hasIncluded) return 'Centang minimal satu item dulu ya.';
  final p = s.preview;
  final parts = <String>[
    if (p.transactionCount > 0) '${p.transactionCount} transaksi per kategori',
    for (final b in p.debtBuckets) 'piutang ${b.personName} ${rupiah(b.amount)}',
  ];
  if (parts.isEmpty) return 'Total dicatat masih nol, cek harga itemnya ya.';
  return 'Jadi ${parts.join(' + ')}';
}
