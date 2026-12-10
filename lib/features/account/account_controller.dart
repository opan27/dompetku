// Logika layar Akun (PRD §6.11): isi kartu profil, teks pilihan periode
// budget (PRD §5), dan simpan pengaturan periode lewat repository.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../home/home_controller.dart' show avatarInitialsOf;

// ─── Profil ──────────────────────────────────────────────────────────────

/// Isi kartu profil kuning.
class AccountProfile {
  const AccountProfile({required this.name, required this.initials, required this.line});

  /// Nama panggilan atau "Kamu" kalau belum diisi.
  final String name;

  /// Inisial avatar (maks 2 huruf); null = ikon orang.
  final String? initials;

  /// "7 hari beruntun · 4 dompet".
  final String line;
}

/// "7 hari beruntun · 4 dompet".
String accountProfileLine({required int streak, required int wallets}) => '$streak hari beruntun · $wallets dompet';

final accountProfileProvider = Provider<AccountProfile>((ref) {
  final nickname = ref.watch(nicknameProvider).valueOrNull?.trim();
  final streak = ref.watch(streakProvider).valueOrNull ?? 0;
  final wallets = ref.watch(walletsProvider).valueOrNull?.length ?? 0;
  return AccountProfile(
    name: (nickname == null || nickname.isEmpty) ? 'Kamu' : nickname,
    initials: avatarInitialsOf(nickname),
    line: accountProfileLine(streak: streak, wallets: wallets),
  );
});

// ─── Periode budget ──────────────────────────────────────────────────────

/// Urutan pilihan di sheet (default di atas).
const budgetPeriodModeOrder = [BudgetPeriodMode.salary, BudgetPeriodMode.lastWorkday, BudgetPeriodMode.fixedDay];

/// Nama mode, mis. "Otomatis saat gaji masuk".
String budgetPeriodModeTitle(BudgetPeriodMode m) => switch (m) {
      BudgetPeriodMode.salary => 'Otomatis saat gaji masuk',
      BudgetPeriodMode.lastWorkday => 'Akhir bulan',
      BudgetPeriodMode.fixedDay => 'Tanggal tetap',
    };

/// Penjelasan singkat tiap mode.
String budgetPeriodModeHint(BudgetPeriodMode m) => switch (m) {
      BudgetPeriodMode.salary =>
        'Mulai pas Gaji pertama masuk (tgl 25–3). Belum gajian sampai tgl 3? Mulai tgl 1 aja.',
      BudgetPeriodMode.lastWorkday => 'Mulai di hari kerja terakhir tiap bulan. Jatuh Sabtu/Minggu? Maju ke Jumat.',
      BudgetPeriodMode.fixedDay => 'Mulai di tanggal yang sama tiap bulan, cocok kalau gajian selalu tgl segitu.',
    };

/// Ringkasan pengaturan di baris menu, mis. "Tanggal tetap · tgl 25".
String budgetPeriodSummary(BudgetPeriodSettings s) =>
    s.mode == BudgetPeriodMode.fixedDay ? '${budgetPeriodModeTitle(s.mode)} · tgl ${s.day}' : budgetPeriodModeTitle(s.mode);

/// Teks tombol tanggal mulai, mis. "Mulai tgl 25".
String budgetPeriodDayLabel(int day) => 'Mulai tgl $day';

/// Pesan sukses setelah pengaturan periode disimpan.
const budgetPeriodSavedMessage = 'Periode budget disimpan. Budget & statistik ikut menyesuaikan.';

final accountControllerProvider = Provider((ref) => AccountController(ref));

class AccountController {
  AccountController(this._ref);
  final Ref _ref;

  /// Simpan pengaturan periode. Mengembalikan pesan error (siap tampil)
  /// atau null kalau berhasil.
  Future<String?> saveBudgetPeriod(BudgetPeriodSettings s) async {
    try {
      await _ref.read(settingsRepositoryProvider).setBudgetPeriodSettings(s);
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }
}
