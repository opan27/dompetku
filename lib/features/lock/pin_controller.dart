import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../services/biometric_preference.dart';
import '../../services/biometric_service.dart';
import '../../services/pin_service.dart';
import 'app_lock_controller.dart';

/// Tahap layar PIN.
enum PinPhase {
  /// Membaca apakah PIN sudah ada.
  loading,

  /// Buat PIN: ketik pertama.
  create,

  /// Buat PIN: ketik ulang (konfirmasi).
  confirm,

  /// PIN baru tersimpan (Dompi rayain + tanya sidik jari).
  created,

  /// Buka kunci.
  unlock,
}

/// Jawaban pertanyaan "Mau buka pakai sidik jari?" setelah PIN dibuat.
enum BioOffer {
  /// Perangkat tidak mendukung → tidak ditanya.
  none,

  /// Sedang ditanya.
  asking,

  /// Menunggu verifikasi sidik jari.
  enabling,

  /// Berhasil diaktifkan.
  enabled,

  /// Batal / gagal / tidak tersedia → tetap mati.
  failed,
}

@immutable
class PinState {
  const PinState({
    this.phase = PinPhase.loading,
    this.entered = '',
    this.checking = false,
    this.message,
    this.isError = false,
    this.lockedUntil,
    this.secondsLeft = 0,
    this.shakeTick = 0,
    this.showBiometric = false,
    this.bioOffer = BioOffer.none,
    this.goTo,
  });

  final PinPhase phase;

  /// Digit yang sudah diketik (tidak pernah disimpan di luar memori).
  final String entered;

  /// Sedang memeriksa / menyimpan PIN.
  final bool checking;

  /// Pesan di bawah judul (error atau info); null = pakai teks bawaan tahap.
  final String? message;
  final bool isError;

  /// Non-null selama dikunci karena kebanyakan salah.
  final DateTime? lockedUntil;

  /// Sisa detik kunci (dibulatkan ke atas).
  final int secondsLeft;

  /// Naik setiap kali kotak PIN perlu digoyang.
  final int shakeTick;

  /// Tombol sidik jari di keypad (aktif & tersedia).
  final bool showBiometric;
  final BioOffer bioOffer;

  /// Route tujuan setelah berhasil masuk; layar yang menavigasi.
  final String? goTo;

  bool get isLocked => lockedUntil != null;

  /// Keypad menerima angka.
  bool get canType =>
      !checking &&
      !isLocked &&
      goTo == null &&
      (phase == PinPhase.create || phase == PinPhase.confirm || phase == PinPhase.unlock);

  PinState copyWith({
    PinPhase? phase,
    String? entered,
    bool? checking,
    String? Function()? message,
    bool? isError,
    DateTime? Function()? lockedUntil,
    int? secondsLeft,
    int? shakeTick,
    bool? showBiometric,
    BioOffer? bioOffer,
    String? goTo,
  }) =>
      PinState(
        phase: phase ?? this.phase,
        entered: entered ?? this.entered,
        checking: checking ?? this.checking,
        message: message != null ? message() : this.message,
        isError: isError ?? this.isError,
        lockedUntil: lockedUntil != null ? lockedUntil() : this.lockedUntil,
        secondsLeft: secondsLeft ?? this.secondsLeft,
        shakeTick: shakeTick ?? this.shakeTick,
        showBiometric: showBiometric ?? this.showBiometric,
        bioOffer: bioOffer ?? this.bioOffer,
        goTo: goTo ?? this.goTo,
      );
}

/// Teks pesan (dipakai juga di test).
abstract final class PinMessages {
  static const mismatch = 'PIN nggak sama. Ulang dari awal, ya!';
  static String wrong(int left) => 'PIN salah, sisa $left kesempatan';
  static const lockOver = 'Oke, udah bisa coba lagi.';
  static const bioFailed = 'Sidik jari nggak kebaca. Pakai PIN aja, ya.';
  static const bioEnabled = 'Sidik jari aktif! Lain kali tinggal tempel jari.';
  static const bioNotEnabled = 'Sidik jari belum aktif. Bisa dinyalakan nanti di Akun.';
}

/// Logika layar PIN: buat (2× konfirmasi), buka kunci, kunci 30 dtk,
/// sidik jari. Penyimpanan & penguncian ada di [PinService].
class PinController extends AutoDisposeNotifier<PinState> {
  Timer? _ticker;
  String? _firstPin;
  bool _bioBusy = false;

  PinService get _pin => ref.read(pinServiceProvider);
  BiometricPreference get _bio => ref.read(biometricPreferenceProvider);
  DateTime _now() => ref.read(clockProvider)();

  @override
  PinState build() {
    ref.onDispose(() => _ticker?.cancel());
    Future.microtask(_init);
    return const PinState();
  }

  Future<void> _init() async {
    if (!await _pin.hasPin()) {
      state = state.copyWith(phase: PinPhase.create);
      return;
    }
    final lock = await _pin.lockState();
    final bio = await _bio.shouldPromptOnUnlock();
    state = state.copyWith(phase: PinPhase.unlock, showBiometric: bio);
    if (lock.lockedUntil != null) _startLock(lock.lockedUntil!);
    // Sidik jari otomatis saat layar muncul; gagal/batal → tetap bisa PIN.
    if (bio) await tryBiometric(auto: true);
  }

  void input(String digit) {
    if (!state.canType || state.entered.length >= PinService.pinLength) return;
    final entered = state.entered + digit;
    state = state.copyWith(entered: entered, message: state.isError ? () => null : null, isError: false);
    if (entered.length == PinService.pinLength) _submit(entered);
  }

  void backspace() {
    if (!state.canType || state.entered.isEmpty) return;
    state = state.copyWith(entered: state.entered.substring(0, state.entered.length - 1));
  }

  /// Back di tahap konfirmasi → ulang dari ketik pertama.
  void restartCreate() {
    if (state.phase != PinPhase.confirm || state.checking) return;
    _firstPin = null;
    state = state.copyWith(phase: PinPhase.create, entered: '', message: () => null, isError: false);
  }

  Future<void> _submit(String pin) async {
    switch (state.phase) {
      case PinPhase.create:
        _firstPin = pin;
        state = state.copyWith(phase: PinPhase.confirm, entered: '');
      case PinPhase.confirm:
        await _confirm(pin);
      case PinPhase.unlock:
        await _verify(pin);
      case PinPhase.loading:
      case PinPhase.created:
        break;
    }
  }

  Future<void> _confirm(String pin) async {
    if (pin != _firstPin) {
      _firstPin = null;
      state = state.copyWith(
        phase: PinPhase.create,
        entered: '',
        message: () => PinMessages.mismatch,
        isError: true,
        shakeTick: state.shakeTick + 1,
      );
      return;
    }
    state = state.copyWith(checking: true);
    await _pin.setPin(pin);
    _firstPin = null;
    final available = await ref.read(biometricAvailableProvider.future);
    state = state.copyWith(
      phase: PinPhase.created,
      checking: false,
      bioOffer: available ? BioOffer.asking : BioOffer.none,
    );
  }

  Future<void> _verify(String pin) async {
    state = state.copyWith(checking: true);
    final result = await _pin.verify(pin);
    switch (result.status) {
      case PinVerifyStatus.ok:
        _finish();
      case PinVerifyStatus.wrong:
        state = state.copyWith(
          checking: false,
          entered: '',
          message: () => PinMessages.wrong(result.attemptsLeft),
          isError: true,
          shakeTick: state.shakeTick + 1,
        );
      case PinVerifyStatus.locked:
        state = state.copyWith(checking: false, entered: '', message: () => null, shakeTick: state.shakeTick + 1);
        _startLock(result.lockedUntil ?? _now().add(PinService.lockDuration));
      case PinVerifyStatus.noPin:
        state = state.copyWith(checking: false, entered: '', phase: PinPhase.create);
    }
  }

  // ─── Kunci 30 detik ───────────────────────────────────────────────────

  void _startLock(DateTime until) {
    _ticker?.cancel();
    state = state.copyWith(lockedUntil: () => until, entered: '', isError: true);
    _tick();
    if (state.isLocked) _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final until = state.lockedUntil;
    if (until == null) return;
    final left = until.difference(_now());
    if (left <= Duration.zero) {
      _ticker?.cancel();
      _ticker = null;
      state = state.copyWith(
          lockedUntil: () => null, secondsLeft: 0, message: () => PinMessages.lockOver, isError: false);
      return;
    }
    // Bulatkan ke atas: 29,2 dtk tampil "30".
    final seconds = (left.inMilliseconds + 999) ~/ 1000;
    if (seconds != state.secondsLeft) state = state.copyWith(secondsLeft: seconds);
  }

  // ─── Sidik jari ───────────────────────────────────────────────────────

  /// Buka pakai sidik jari. [auto] = dipanggil otomatis saat layar muncul
  /// (batal tidak dianggap error, cukup diam di layar PIN).
  Future<void> tryBiometric({bool auto = false}) async {
    if (_bioBusy || state.goTo != null || state.phase != PinPhase.unlock) return;
    _bioBusy = true;
    try {
      final ok = await _bio.unlock();
      if (ok) {
        await _pin.resetFailures();
        _ticker?.cancel();
        state = state.copyWith(lockedUntil: () => null);
        _finish();
      } else if (!auto) {
        state = state.copyWith(message: () => PinMessages.bioFailed, isError: false);
      }
    } finally {
      _bioBusy = false;
    }
  }

  /// Jawaban "Mau buka pakai sidik jari?" setelah PIN dibuat.
  Future<void> answerBiometric(bool yes) async {
    if (state.bioOffer != BioOffer.asking) return;
    if (!yes) {
      // Nanti saja: preferensi tetap mati (default false), langsung masuk.
      state = state.copyWith(bioOffer: BioOffer.failed);
      _finish();
      return;
    }
    state = state.copyWith(bioOffer: BioOffer.enabling);
    final result = await _bio.setEnabled(true);
    final ok = result == BiometricToggleResult.enabled;
    state = state.copyWith(
      bioOffer: ok ? BioOffer.enabled : BioOffer.failed,
      message: () => ok ? PinMessages.bioEnabled : PinMessages.bioNotEnabled,
      isError: false,
    );
  }

  /// Tombol "Masuk ke dompetku".
  void enterApp() {
    if (state.phase == PinPhase.created && state.bioOffer != BioOffer.enabling) _finish();
  }

  void _finish() {
    if (state.goTo != null) return;
    final target = ref.read(appLockProvider).unlock();
    state = state.copyWith(checking: false, entered: '', goTo: target);
  }
}

final pinControllerProvider = NotifierProvider.autoDispose<PinController, PinState>(PinController.new);
