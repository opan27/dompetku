import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_router.dart';
import '../../core/tokens.dart';
import '../../data/providers.dart';
import '../lock/app_lock_controller.dart';

/// Rapikan nama panggilan: buang spasi di ujung, spasi ganda jadi satu,
/// potong ke [AppSize.nicknameMaxLength]. Kosong → null.
String? cleanNickname(String raw) {
  final name = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (name.isEmpty) return null;
  if (name.length <= AppSize.nicknameMaxLength) return name;
  return name.substring(0, AppSize.nicknameMaxLength).trimRight();
}

/// Teks pesan (dipakai juga di test).
abstract final class NicknameMessages {
  static const empty = 'Isi dulu nama panggilanmu, atau pilih "Nanti aja".';
  static const saveFailed = 'Waduh, namanya gagal disimpan. Coba lagi, ya.';
}

@immutable
class NicknameState {
  const NicknameState({this.loading = true, this.saved, this.saving = false, this.error});

  /// Sedang membaca nama yang pernah disimpan.
  final bool loading;

  /// Nama yang sudah tersimpan (isi ulang kalau intro diulang sebelum PIN dibuat).
  final String? saved;
  final bool saving;
  final String? error;

  NicknameState copyWith({bool? loading, String? saved, bool? saving, String? Function()? error}) => NicknameState(
        loading: loading ?? this.loading,
        saved: saved ?? this.saved,
        saving: saving ?? this.saving,
        error: error != null ? error() : this.error,
      );
}

/// Langkah nama panggilan (PRD §6.12 → onboarding): simpan ke settings
/// [SettingKeys.nickname], lalu lanjut Buat PIN.
class NicknameController extends AutoDisposeNotifier<NicknameState> {
  @override
  NicknameState build() {
    Future.microtask(_load);
    return const NicknameState();
  }

  Future<void> _load() async {
    String? saved;
    try {
      saved = await ref.read(settingsRepositoryProvider).getString(SettingKeys.nickname);
    } catch (_) {
      // Gagal baca → mulai kosong saja.
    }
    state = state.copyWith(loading: false, saved: saved);
  }

  /// Hapus pesan error saat user mengetik lagi.
  void edited() {
    if (state.error != null) state = state.copyWith(error: () => null);
  }

  /// Tombol "Lanjut". Mengembalikan route tujuan (Buat PIN) atau null kalau
  /// nama kosong / gagal disimpan (pesan di [NicknameState.error]).
  Future<String?> submit(String raw) async {
    if (state.saving) return null;
    final name = cleanNickname(raw);
    if (name == null) {
      state = state.copyWith(error: () => NicknameMessages.empty);
      return null;
    }
    state = state.copyWith(saving: true, error: () => null);
    try {
      await ref.read(settingsRepositoryProvider).setString(SettingKeys.nickname, name);
    } catch (_) {
      state = state.copyWith(saving: false, error: () => NicknameMessages.saveFailed);
      return null;
    }
    state = state.copyWith(saving: false, saved: name);
    return _next();
  }

  /// Tombol "Nanti aja": nama tidak diubah, langsung Buat PIN.
  String? skip() => state.saving ? null : _next();

  String _next() {
    ref.read(appLockProvider).finishIntro();
    return AppRoutes.lock;
  }
}

final nicknameControllerProvider =
    NotifierProvider.autoDispose<NicknameController, NicknameState>(NicknameController.new);
