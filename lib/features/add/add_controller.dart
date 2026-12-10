// Logika layar Catat transaksi (PRD §6.4): state form + aksi simpan/hapus.
// Semua tulis lewat transactionRepositoryProvider (saldo transfer & validasi
// tipe kategori ditangani repository). Widget hanya membaca state ini.
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/widgets/keypad.dart';
import '../../data/database.dart';
import '../../data/providers.dart';

/// Pesan kalau gagal simpan karena error tak terduga (bukan validasi).
const addUnknownError = 'Waduh, gagal nyimpen. Coba lagi ya.';

/// Panjang maksimal catatan.
const addNoteMaxLength = 120;

@immutable
class AddState {
  const AddState({
    required this.date,
    this.original,
    this.notFound = false,
    this.type = TxType.expense,
    this.amount = 0,
    this.walletId,
    this.toWalletId,
    this.categoryId,
    this.note = '',
    this.saving = false,
  });

  /// Isi form dari transaksi lama (mode edit).
  AddState.fromTx(Transaction tx)
      : this(
          original: tx,
          date: tx.date,
          type: tx.type,
          amount: tx.amount,
          walletId: tx.walletId,
          toWalletId: tx.toWalletId,
          categoryId: tx.categoryId,
          note: tx.note,
        );

  /// Transaksi yang diedit; null = catat baru.
  final Transaction? original;

  /// Mode edit tapi transaksinya sudah tidak ada.
  final bool notFound;
  final TxType type;

  /// Nominal int rupiah.
  final int amount;

  /// Dompet (asal, untuk transfer).
  final int? walletId;

  /// Dompet tujuan (khusus transfer).
  final int? toWalletId;
  final int? categoryId;
  final String note;
  final DateTime date;
  final bool saving;

  bool get isEdit => original != null;
  bool get isTransfer => type == TxType.transfer;

  /// Simpan aktif hanya jika nominal > 0, dompet terpilih, dan (transfer)
  /// dompet tujuan terpilih & beda dengan asal.
  bool get canSave =>
      !saving &&
      amount > 0 &&
      walletId != null &&
      (!isTransfer || (toWalletId != null && toWalletId != walletId));

  /// Argumen [walletChoicesProvider]: dompet lama tetap tampil walau diarsipkan.
  ({int? from, int? to}) get walletKeep => (from: original?.walletId, to: original?.toWalletId);

  AddState copyWith({
    TxType? type,
    int? amount,
    Object? walletId = _keep,
    Object? toWalletId = _keep,
    Object? categoryId = _keep,
    String? note,
    DateTime? date,
    bool? saving,
  }) =>
      AddState(
        original: original,
        notFound: notFound,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        walletId: identical(walletId, _keep) ? this.walletId : walletId as int?,
        toWalletId: identical(toWalletId, _keep) ? this.toWalletId : toWalletId as int?,
        categoryId: identical(categoryId, _keep) ? this.categoryId : categoryId as int?,
        note: note ?? this.note,
        date: date ?? this.date,
        saving: saving ?? this.saving,
      );
}

const Object _keep = Object();

/// Hasil [AddController.save]: `id` transaksi kalau berhasil, `error` kalau gagal.
typedef AddSaveResult = ({int? id, String? error});

/// Controller per layar; argumen = id transaksi (null = catat baru).
/// Kunci [addControllerProvider]. [txId] diisi = edit transaksi. Untuk catat
/// baru, [type] & [walletId] boleh diisi sebagai isian awal (mis. aksi
/// Top up / Transfer dari kartu Dompet).
@immutable
class AddArgs {
  const AddArgs({this.txId, this.type, this.walletId});

  final int? txId;
  final TxType? type;
  final int? walletId;

  @override
  bool operator ==(Object other) =>
      other is AddArgs && other.txId == txId && other.type == type && other.walletId == walletId;

  @override
  int get hashCode => Object.hash(txId, type, walletId);
}

final addControllerProvider =
    AsyncNotifierProvider.autoDispose.family<AddController, AddState, AddArgs>(AddController.new);

class AddController extends AutoDisposeFamilyAsyncNotifier<AddState, AddArgs> {
  TransactionRepository get _repo => ref.read(transactionRepositoryProvider);

  @override
  Future<AddState> build(AddArgs arg) async {
    final now = ref.read(clockProvider)();
    final txId = arg.txId;
    if (txId == null) {
      // Dompet pertama langsung terpilih supaya nyatat cukup ketik nominal + Simpan.
      // Dompet isian awal dipakai hanya kalau masih aktif (tidak diarsipkan).
      final wallets = await ref.read(walletsProvider.future);
      final wanted = wallets.any((w) => w.id == arg.walletId) ? arg.walletId : null;
      return AddState(
        date: now,
        type: arg.type ?? TxType.expense,
        walletId: wanted ?? (wallets.isEmpty ? null : wallets.first.id),
      );
    }
    final tx = await _repo.getById(txId);
    return tx == null ? AddState(date: now, notFound: true) : AddState.fromTx(tx);
  }

  void _update(AddState Function(AddState s) f) {
    final s = state.valueOrNull;
    if (s != null && !s.saving) state = AsyncData(f(s));
  }

  /// Ganti tipe. Kategori dikosongkan (kategori beda per tipe), kecuali
  /// kembali ke tipe asli transaksi yang diedit.
  void setType(TxType type) => _update((s) {
        if (s.type == type) return s;
        final o = s.original;
        return s.copyWith(
          type: type,
          categoryId: o != null && o.type == type ? o.categoryId : null,
          toWalletId: type == TxType.transfer ? s.toWalletId : null,
        );
      });

  void addDigits(String digits) => _update((s) => s.copyWith(amount: applyAmountDigits(s.amount, digits)));

  void backspace() => _update((s) => s.copyWith(amount: removeAmountDigit(s.amount)));

  /// Pilih kategori; ketuk lagi yang sama = batal pilih.
  void pickCategory(int id) => _update((s) => s.copyWith(categoryId: s.categoryId == id ? null : id));

  /// Pilih dompet (asal). Kalau sama dengan tujuan transfer, keduanya ditukar.
  void pickWallet(int id) => _update((s) {
        if (s.walletId == id) return s;
        final swap = s.toWalletId == id;
        return s.copyWith(walletId: id, toWalletId: swap ? s.walletId : s.toWalletId);
      });

  /// Pilih dompet tujuan transfer. Sama dengan dompet asal = ditolak.
  void pickToWallet(int id) => _update((s) => id == s.walletId ? s : s.copyWith(toWalletId: id));

  /// Ganti tanggal; jam lama dipertahankan (dipotong ke sekarang kalau
  /// jadinya hari ini tapi jamnya belum lewat).
  void setDate(DateTime day) => _update((s) => s.copyWith(
        date: _notFuture(DateTime(day.year, day.month, day.day, s.date.hour, s.date.minute, s.date.second)),
      ));

  /// Ganti jam & menit; tanggal tetap. Hari ini + jam yang belum lewat →
  /// dipotong ke sekarang (transaksi tidak boleh di masa depan).
  void setTime(int hour, int minute) => _update((s) => s.copyWith(
        date: _notFuture(DateTime(s.date.year, s.date.month, s.date.day, hour, minute)),
      ));

  /// Waktu di hari ini yang melewati sekarang → sekarang. Tanggal lain
  /// dibiarkan (tanggal masa depan hanya mungkin dari transaksi lama yang
  /// diedit; date picker tidak menawarkannya).
  DateTime _notFuture(DateTime date) {
    final now = ref.read(clockProvider)();
    final sameDay = date.year == now.year && date.month == now.month && date.day == now.day;
    return sameDay && date.isAfter(now) ? now : date;
  }

  void setNote(String note) {
    final s = state.valueOrNull;
    if (s != null) state = AsyncData(s.copyWith(note: note));
  }

  /// Simpan lewat repository. Berhasil → `id` transaksi (baru atau yang
  /// diedit); gagal → `error` (Bahasa Indonesia, apa adanya dari repository).
  /// Keduanya null kalau form belum bisa disimpan.
  Future<AddSaveResult> save() async {
    final s = state.valueOrNull;
    if (s == null || !s.canSave) return (id: null, error: null);
    state = AsyncData(s.copyWith(saving: true));
    try {
      final note = s.note.trim();
      final o = s.original;
      final int id;
      if (o != null) {
        id = o.id;
        await _repo.update(o.copyWith(
          type: s.type,
          amount: s.amount,
          walletId: s.walletId!,
          toWalletId: Value(s.isTransfer ? s.toWalletId : null),
          categoryId: Value(s.isTransfer ? null : s.categoryId),
          note: note,
          date: s.date,
        ));
      } else if (s.isTransfer) {
        id = await _repo.transfer(
            fromWalletId: s.walletId!, toWalletId: s.toWalletId!, amount: s.amount, note: note, date: s.date);
      } else {
        id = await _repo.add(
            type: s.type, amount: s.amount, walletId: s.walletId!, categoryId: s.categoryId, note: note, date: s.date);
      }
      return (id: id, error: null);
    } on DataException catch (e) {
      return (id: null, error: e.message);
    } catch (_) {
      return (id: null, error: addUnknownError);
    } finally {
      final now = state.valueOrNull;
      if (now != null) state = AsyncData(now.copyWith(saving: false));
    }
  }

  /// Hapus transaksi yang diedit. Mengembalikan baris yang dihapus untuk
  /// "Urungkan" ([undoDelete]); null kalau sudah tidak ada.
  Future<Transaction?> delete() async {
    final id = state.valueOrNull?.original?.id;
    if (id == null) return null;
    return _repo.delete(id);
  }
}

/// Pesan kalau tombol "Urungkan" gagal memulihkan transaksi.
const undoFailedMessage = 'Gagal mengurungkan. Transaksinya udah nggak bisa dibalikin.';

/// Pulihkan transaksi hasil [AddController.delete] (tombol "Urungkan").
/// Dipanggil dengan repository yang ditangkap sebelum layar ditutup.
/// false = gagal (mis. dompetnya sudah dihapus); tidak pernah melempar.
Future<bool> undoDelete(TransactionRepository repo, Transaction tx) async {
  try {
    await repo.restore(tx);
    return true;
  } catch (_) {
    return false;
  }
}

/// Label tombol tanggal: "Hari ini", "Kemarin", "6 Des", atau "6 Des 2025".
String addDateLabel(DateTime date, DateTime today) {
  final d = DateTime(date.year, date.month, date.day);
  final t = DateTime(today.year, today.month, today.day);
  if (d == t) return 'Hari ini';
  if (d == DateTime(t.year, t.month, t.day - 1)) return 'Kemarin';
  return DateFormat(d.year == t.year ? 'd MMM' : 'd MMM y', 'id').format(d);
}

/// Label tombol jam, format 24 jam: "09.05".
String addTimeLabel(DateTime date) => DateFormat('HH.mm', 'id').format(date);
