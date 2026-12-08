import 'package:drift/drift.dart';

import '../database.dart';
import '../models.dart';

/// Target tabungan + riwayat setoran (`goal_deposits`).
///
/// Kolom `goals.saved` adalah total setoran yang dijaga sinkron setiap kali
/// setoran ditambah/dihapus (dalam satu transaksi DB).
class GoalRepository {
  GoalRepository(this._db);
  final AppDatabase _db;

  /// Semua target, urut tenggat terdekat (tanpa tenggat di akhir).
  Stream<List<GoalProgress>> watchGoals() {
    final q = _db.select(_db.goals)
      ..orderBy([
        (g) => OrderingTerm(expression: g.deadline, nulls: NullsOrder.last),
        (g) => OrderingTerm.asc(g.id),
      ]);
    return q.watch().map((rows) => rows.map(GoalProgress.new).toList());
  }

  Stream<GoalProgress?> watchGoal(int id) =>
      (_db.select(_db.goals)..where((g) => g.id.equals(id)))
          .watchSingleOrNull()
          .map((g) => g == null ? null : GoalProgress(g));

  /// Riwayat setoran satu target, terbaru dulu.
  Stream<List<GoalDeposit>> watchDeposits(int goalId) =>
      (_db.select(_db.goalDeposits)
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
    return _db.into(_db.goals).insert(GoalsCompanion.insert(
        name: name.trim(), target: target, deadline: Value(deadline)));
  }

  /// Ubah nama/target/tenggat. `saved` tidak diubah lewat sini.
  Future<void> update({
    required int id,
    required String name,
    required int target,
    DateTime? deadline,
  }) async {
    _check(name, target);
    await (_db.update(_db.goals)..where((g) => g.id.equals(id))).write(
        GoalsCompanion(
            name: Value(name.trim()),
            target: Value(target),
            deadline: Value(deadline)));
  }

  /// Hapus target (setoran ikut terhapus lewat FK cascade).
  Future<void> delete(int id) =>
      (_db.delete(_db.goals)..where((g) => g.id.equals(id))).go();

  /// "+ Tabung": catat setoran dan tambah `saved`. Mengembalikan id setoran.
  Future<int> addDeposit(int goalId, int amount, {DateTime? date}) async {
    if (amount <= 0) {
      throw const InvalidInputException(
          'Nominal setoran harus lebih dari nol.');
    }
    return _db.transaction(() async {
      final id = await _db.into(_db.goalDeposits).insert(
          GoalDepositsCompanion.insert(
              goalId: goalId, amount: amount, date: date ?? DateTime.now()));
      await _db.customUpdate(
        'UPDATE goals SET saved = saved + ? WHERE id = ?',
        variables: [Variable.withInt(amount), Variable.withInt(goalId)],
        updates: {_db.goals},
      );
      return id;
    });
  }

  /// Hapus satu setoran dan kurangi `saved` (minimum 0).
  Future<void> deleteDeposit(int depositId) => _db.transaction(() async {
        final d = await (_db.select(_db.goalDeposits)
              ..where((x) => x.id.equals(depositId)))
            .getSingleOrNull();
        if (d == null) return;
        await (_db.delete(_db.goalDeposits)
              ..where((x) => x.id.equals(depositId)))
            .go();
        await _db.customUpdate(
          'UPDATE goals SET saved = MAX(saved - ?, 0) WHERE id = ?',
          variables: [Variable.withInt(d.amount), Variable.withInt(d.goalId)],
          updates: {_db.goals},
        );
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
