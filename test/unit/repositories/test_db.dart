// Helper DB in-memory untuk test repository. Seed bawaan onCreate:
// dompet 1 Cash, 2 BCA, 3 GoPay, 4 Dana; kategori 1–6 pengeluaran
// (Makan, Transport, Kos, Kuota, Nongkrong, Belanja), 7 Gaji & 8 Lainnya
// pemasukan.
import 'package:dompetku/data/database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

const cashId = 1;
const bcaId = 2;
const gopayId = 3;
const makanId = 1;
const transportId = 2;
const gajiId = 7;

AppDatabase newTestDb() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory());
}
