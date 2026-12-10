import 'package:drift/drift.dart';

import '../database.dart';
import '../models.dart';
import 'settings_repository.dart';
import 'transaction_repository.dart';

/// Warna dompet Celengan yang dibuat otomatis (= `AppColors.pink` di
/// lib/core/tokens.dart; lib/data tidak boleh bergantung pada tema Flutter).
const celenganWalletColor = '#FFD1E1';

/// Target tabungan + riwayat setoran (`goal_deposits`).
///
/// Kolom `goals.saved` adalah total setoran yang dijaga sinkron setiap kali
/// setoran ditambah/dihapus (dalam satu transaksi DB).
///
/// **Celengan (PRD §6.9).** Setoran boleh memotong saldo dompet: dicatat
/// sebagai transfer biasa (lewat [TransactionRepository]) dari dompet asal
/// ke dompet "Celengan", jadi saldo per dompet konsisten dan total saldo
/// tidak berubah. Dompet Celengan dibuat otomatis saat pertama dibutuhkan
/// (idnya disimpan di settings [SettingKeys.celenganWalletId]). Tautan
/// setoran → transfer disimpan di settings [SettingKeys.goalDepositTx]
/// (tanpa ubah skema DB). Setoran + transfer + tautan ditulis atomik.
class GoalRepository {
  GoalRepository(this._db)
      : _tx = TransactionRepository(_db),
        _settings = SettingsRepository(_db);
  final AppDatabase _db;
  final TransactionRepository _tx;
  final SettingsRepository _settings;

  /// Nama dompet tujuan setoran yang memotong saldo.
  static const celenganName = 'Celengan';

  /// Semua target, urut tenggat terdekat (tanpa tenggat di akhir).
  Stream<List<GoalProgress>> watchGoals() {
    final q = _db.select(_db.goals)
      ..orderBy([
        (g) => OrderingTerm(expression: g.deadline, nulls: NullsOrder.last),
        (g) => OrderingTerm.asc(g.id),
      ]);
    return q.watch().map((rows) => rows.map(GoalProgress.new).toList());
  }

  Stream<GoalProgress?> watchGoal(int id) => (_db.select(_db.goals)..where((g) => g.id.equals(id)))
      .watchSingleOrNull()
      .map((g) => g == null ? null : GoalProgress(g));

  /// Riwayat setoran satu target, terbaru dulu.
  Stream<List<GoalDeposit>> watchDeposits(int goalId) => (_db.select(_db.goalDeposits)
        ..where((d) => d.goalId.equals(goalId))
        ..orderBy([
          (d) => OrderingTerm.desc(d.date),
          (d) => OrderingTerm.desc(d.id),
        ]))
      .watch();

  Future<int> add({
    required String name,
    required int target,
    DateTime? deadline,
  }) async {
    _check(name, target);
    return _db
        .into(_db.goals)
        .insert(GoalsCompanion.insert(name: name.trim(), target: target, deadline: Value(deadline)));
  }

  /// Ubah nama/target/tenggat. `saved` tidak diubah lewat sini.
  Future<void> update({
    required int id,
    required String name,
    required int target,
    DateTime? deadline,
  }) async {
    _check(name, target);
    await (_db.update(_db.goals)..where((g) => g.id.equals(id)))
        .write(GoalsCompanion(name: Value(name.trim()), target: Value(target), deadline: Value(deadline)));
  }

  /// Setoran satu target + transfer Celengan terkait (jika ada), terbaru
  /// dulu. Ikut berubah saat setoran, tautan, atau transaksinya berubah.
  Stream<List<GoalDepositView>> watchDepositViews(int goalId) {
    final d = _db.goalDeposits;
    final s = _db.settings;
    final t = _db.transactions;
    final w = _db.wallets;
    final q = _db.select(d).join([
      leftOuterJoin(s, s.key.equalsExp(const Constant(SettingKeys.goalDepositTxPrefix) + d.id.cast<String>())),
      leftOuterJoin(t, t.id.equalsExp(s.value.cast<int>()) & t.type.equalsValue(TxType.transfer)),
      leftOuterJoin(w, w.id.equalsExp(t.walletId)),
    ])
      ..where(d.goalId.equals(goalId))
      ..orderBy([OrderingTerm.desc(d.date), OrderingTerm.desc(d.id)]);
    return q.watch().map((rows) => rows
        .map((r) => GoalDepositView(
              deposit: r.readTable(d),
              transfer: r.readTableOrNull(t),
              fromWallet: r.readTableOrNull(w),
            ))
        .toList());
  }

  /// Hapus target. Setoran ikut terhapus (FK cascade) dan tautan ke
  /// transfer Celengan dibersihkan, tapi **transfernya tetap ada**: uangnya
  /// memang sudah di Celengan, jadi saldo dompet tidak berubah diam-diam.
  Future<void> delete(int id) => _db.transaction(() async {
        final ids = await (_db.selectOnly(_db.goalDeposits)
              ..addColumns([_db.goalDeposits.id])
              ..where(_db.goalDeposits.goalId.equals(id)))
            .map((r) => r.read(_db.goalDeposits.id)!)
            .get();
        for (final depositId in ids) {
          await _settings.remove(SettingKeys.goalDepositTx(depositId));
        }
        await (_db.delete(_db.goals)..where((g) => g.id.equals(id))).go();
      });

  /// Dompet "Celengan"; dibuat jika belum ada, dibuka lagi jika diarsipkan.
  /// Urutan cari: id tersimpan di settings → dompet bernama "Celengan"
  /// (huruf besar/kecil diabaikan) → buat baru (jenis cash, saldo awal 0).
  Future<Wallet> ensureCelenganWallet() => _db.transaction(() async {
        final storedId = await _settings.getInt(SettingKeys.celenganWalletId);
        Wallet? w;
        if (storedId != null) {
          w = await (_db.select(_db.wallets)..where((x) => x.id.equals(storedId))).getSingleOrNull();
        }
        w ??= await (_db.select(_db.wallets)
              ..where((x) => x.name.lower().equals(celenganName.toLowerCase()))
              ..orderBy([
                (x) => OrderingTerm.asc(x.archived),
                (x) => OrderingTerm.asc(x.id),
              ])
              ..limit(1))
            .getSingleOrNull();
        if (w == null) {
          final id = await _db.into(_db.wallets).insert(WalletsCompanion.insert(
                name: celenganName,
                kind: WalletKind.cash,
                color: const Value(celenganWalletColor),
              ));
          w = await (_db.select(_db.wallets)..where((x) => x.id.equals(id))).getSingle();
        }
        if (w.archived) {
          await (_db.update(_db.wallets)..where((x) => x.id.equals(w!.id)))
              .write(const WalletsCompanion(archived: Value(false)));
          w = w.copyWith(archived: false);
        }
        if (storedId != w.id) {
          await _settings.setInt(SettingKeys.celenganWalletId, w.id);
        }
        return w;
      });

  /// "+ Tabung": catat setoran dan tambah `saved`. Mengembalikan id setoran.
  ///
  /// Jika [fromWalletId] diisi, saldo dompet itu dipotong lewat transfer
  /// ke dompet Celengan (dibuat otomatis) dengan catatan "Tabung: <nama>".
  /// Semua atomik: gagal di mana pun → tidak ada yang tersimpan.
  /// Lempar [DataException] (pesan siap tampil) jika nominal ≤ 0, target
  /// tidak ada, dompet asal = Celengan / diarsipkan / tidak ada.
  Future<int> addDeposit(
    int goalId,
    int amount, {
    DateTime? date,
    int? fromWalletId,
  }) async {
    if (amount <= 0) {
      throw const InvalidInputException('Nominal setorannya masih nol, isi dulu ya.');
    }
    return _db.transaction(() async {
      final goal = await (_db.select(_db.goals)..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (goal == null) {
        throw const InvalidInputException('Targetnya sudah nggak ada.');
      }
      final when = date ?? DateTime.now();
      int? txId;
      if (fromWalletId != null) {
        final celengan = await ensureCelenganWallet();
        if (fromWalletId == celengan.id) {
          throw const InvalidInputException('Uangnya sudah di Celengan, pilih dompet lain ya.');
        }
        txId = await _tx.transfer(
          fromWalletId: fromWalletId,
          toWalletId: celengan.id,
          amount: amount,
          note: 'Tabung: ${goal.name}',
          date: when,
        );
      }
      final id = await _db
          .into(_db.goalDeposits)
          .insert(GoalDepositsCompanion.insert(goalId: goalId, amount: amount, date: when));
      if (txId != null) {
        await _settings.setInt(SettingKeys.goalDepositTx(id), txId);
      }
      await _db.customUpdate(
        'UPDATE goals SET saved = saved + ? WHERE id = ?',
        variables: [Variable.withInt(amount), Variable.withInt(goalId)],
        updates: {_db.goals},
      );
      return id;
    });
  }

  /// Hapus satu setoran dan kurangi `saved` (minimum 0). Jika setoran itu
  /// memotong saldo, transfer Celengan-nya ikut dihapus (uang kembali ke
  /// dompet asal). Transfer yang sudah dihapus duluan dari Riwayat
  /// diabaikan. Mengembalikan true jika ada transfer yang ikut dihapus.
  Future<bool> deleteDeposit(int depositId) => _db.transaction(() async {
        final d = await (_db.select(_db.goalDeposits)..where((x) => x.id.equals(depositId))).getSingleOrNull();
        if (d == null) return false;
        final key = SettingKeys.goalDepositTx(depositId);
        final txId = await _settings.getInt(key);
        var reverted = false;
        if (txId != null) {
          final tx = await _tx.getById(txId);
          if (tx != null && tx.type == TxType.transfer) {
            await _tx.delete(txId);
            reverted = true;
          }
          await _settings.remove(key);
        }
        await (_db.delete(_db.goalDeposits)..where((x) => x.id.equals(depositId))).go();
        await _db.customUpdate(
          'UPDATE goals SET saved = MAX(saved - ?, 0) WHERE id = ?',
          variables: [Variable.withInt(d.amount), Variable.withInt(d.goalId)],
          updates: {_db.goals},
        );
        return reverted;
      });

  void _check(String name, int target) {
    if (name.trim().isEmpty) {
      throw const InvalidInputException('Nama target belum diisi.');
    }
    if (target <= 0) {
      throw const InvalidInputException('Target harus lebih dari nol.');
    }
  }
}
