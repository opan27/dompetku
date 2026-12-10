// Logika layar Dompet (PRD §6.8, §5): pilihan kartu, URL aksi kartu,
// validasi & simpan form, arsip, hapus (hanya dompet tanpa transaksi).
// Widget Dompet hanya membaca provider di file ini & provider data-layer.
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_router.dart' show AppRoutes;
import '../../core/utils/format.dart';
import '../../core/widgets/count_up_rupiah.dart' show hiddenRupiah;
import '../../data/database.dart';
import '../../data/providers.dart';

/// Panjang nama maksimum (kolom `wallets.name`).
const walletNameMaxLength = 40;

/// Label jenis dompet untuk badge & pilihan jenis.
String walletKindLabel(WalletKind kind) => switch (kind) {
      WalletKind.cash => 'Tunai',
      WalletKind.bank => 'Bank',
      WalletKind.ewallet => 'E-wallet',
      WalletKind.paylater => 'Paylater',
    };

// ─── URL aksi kartu (kontrak query untuk layar lain) ─────────────────────

/// Top up = Catat pemasukan ke dompet ini: `/add?type=income&wallet=<id>`.
String walletTopUpLocation(int id) => '${AppRoutes.add}?type=income&wallet=$id';

/// Transfer dari dompet ini: `/add?type=transfer&from=<id>`.
String walletTransferLocation(int id) => '${AppRoutes.add}?type=transfer&from=$id';

/// Riwayat transaksi dompet ini (asal atau tujuan): `/history?wallet=<id>`.
String walletHistoryLocation(int id) => '${AppRoutes.history}?wallet=$id';

/// Bayar tagihan paylater = Catat transfer KE dompet ini (PRD §5 Paylater):
/// `/add?type=transfer&to=<id>`.
String walletPayBillLocation(int id) => '${AppRoutes.add}?type=transfer&to=$id';

// ─── Paylater ────────────────────────────────────────────────────────────

/// "Jatuh tempo tgl 25".
String dueDayLabel(int day) => 'Jatuh tempo tgl $day';

/// Baris keterangan kartu paylater: lebih bayar, sisa limit, jatuh tempo.
/// [hidden] = nominal disamarkan.
List<String> paylaterDetails(WalletWithBalance w, {required bool hidden}) {
  String money(int v) => hidden ? hiddenRupiah : rupiah(v);
  final limit = w.remainingLimit;
  final due = w.wallet.dueDay;
  return [
    if (w.balance > 0) 'Lebih bayar ${money(w.balance)}',
    if (limit != null) 'Sisa limit ${money(limit)}',
    if (due != null) dueDayLabel(due),
  ];
}

// ─── Tampilan ────────────────────────────────────────────────────────────

/// Saldo disembunyikan (ikut setelan mata di Beranda). Selama setting belum
/// terbaca dianggap `true` supaya nominal tidak sempat berkedip tampil.
final walletsHiddenProvider =
    Provider.autoDispose<bool>((ref) => ref.watch(hideBalanceProvider).valueOrNull ?? true);

/// Kartu terpilih. Sebelum user memilih, kartu pertama terpilih (sesuai desain).
final walletSelectionProvider =
    NotifierProvider.autoDispose<WalletSelection, ({bool picked, int? id})>(WalletSelection.new);

class WalletSelection extends AutoDisposeNotifier<({bool picked, int? id})> {
  @override
  ({bool picked, int? id}) build() => (picked: false, id: null);

  /// Tap kartu: pilih, atau tutup lagi kalau kartu itu sedang terpilih.
  void toggle(int id, {required int? current}) => state = (picked: true, id: current == id ? null : id);

  /// Pilih [id] (mis. dompet yang baru ditambah).
  void select(int id) => state = (picked: true, id: id);
}

/// Id dompet yang sedang terbuka aksinya; null = tidak ada.
final selectedWalletIdProvider = Provider.autoDispose<int?>((ref) {
  final sel = ref.watch(walletSelectionProvider);
  final wallets = ref.watch(walletsProvider).valueOrNull ?? const <WalletWithBalance>[];
  if (!sel.picked) return wallets.isEmpty ? null : wallets.first.id;
  return wallets.any((w) => w.id == sel.id) ? sel.id : null;
});

/// Bagian "Diarsipkan" sedang dibuka?
final archivedExpandedProvider = StateProvider.autoDispose<bool>((ref) => false);

// ─── Form ────────────────────────────────────────────────────────────────

/// Isian form tambah/ubah dompet. [id] null = dompet baru.
class WalletDraft {
  const WalletDraft({
    this.id,
    required this.name,
    required this.kind,
    required this.initialBalance,
    required this.color,
    this.creditLimit,
    this.dueDay,
  });

  final int? id;
  final String name;
  final WalletKind kind;
  final int initialBalance;

  /// Hex "#RRGGBB".
  final String color;

  /// Khusus paylater (opsional): limit kredit > 0 & tanggal jatuh tempo 1–28.
  /// Jenis lain dikosongkan repository.
  final int? creditLimit;
  final int? dueDay;
}

/// Pesan error nama, atau null kalau valid. Unik tanpa beda huruf besar/kecil,
/// termasuk terhadap dompet yang diarsipkan.
String? validateWalletName(String name, Iterable<Wallet> existing, {int? exceptId}) {
  final n = name.trim().toLowerCase();
  if (n.isEmpty) return 'Nama dompet belum diisi.';
  if (n.length > walletNameMaxLength) return 'Nama kepanjangan, maksimal $walletNameMaxLength huruf.';
  final taken = existing.any((w) => w.id != exceptId && w.name.trim().toLowerCase() == n);
  return taken ? 'Nama ini udah dipakai dompet lain.' : null;
}

/// Hasil tombol hapus.
enum WalletDeleteResult { deleted, inUse }

final walletsControllerProvider = Provider((ref) => WalletsController(ref));

class WalletsController {
  WalletsController(this._ref);
  final Ref _ref;

  WalletRepository get _repo => _ref.read(walletRepositoryProvider);

  void toggleSelection(int id) =>
      _ref.read(walletSelectionProvider.notifier).toggle(id, current: _ref.read(selectedWalletIdProvider));

  /// Simpan form. Mengembalikan pesan error (Bahasa Indonesia) atau null kalau berhasil.
  Future<String?> save(WalletDraft d) async {
    final all = await _repo.watchWallets(includeArchived: true).first;
    final error = validateWalletName(d.name, all.map((w) => w.wallet), exceptId: d.id);
    if (error != null) return error;
    try {
      if (d.id == null) {
        final id = await _repo.add(
          name: d.name,
          kind: d.kind,
          initialBalance: d.initialBalance,
          color: d.color,
          creditLimit: d.creditLimit,
          dueDay: d.dueDay,
        );
        _ref.read(walletSelectionProvider.notifier).select(id);
      } else {
        final old = await _repo.getById(d.id!);
        if (old == null) return 'Dompet ini udah nggak ada.';
        await _repo.update(old.copyWith(
          name: d.name,
          kind: d.kind,
          initialBalance: d.initialBalance,
          color: d.color,
          creditLimit: Value(d.creditLimit),
          dueDay: Value(d.dueDay),
        ));
      }
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }

  Future<void> setArchived(int id, bool archived) => _repo.setArchived(id, archived);

  /// Dompet masih punya transaksi/tagihan → tidak bisa dihapus, hanya diarsipkan.
  Future<bool> isInUse(int id) => _repo.isInUse(id);

  Future<WalletDeleteResult> delete(int id) async {
    try {
      await _repo.delete(id);
      return WalletDeleteResult.deleted;
    } on WalletInUseException {
      return WalletDeleteResult.inUse;
    }
  }
}
