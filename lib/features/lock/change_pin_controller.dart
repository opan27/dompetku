import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../services/pin_service.dart';
import 'pin_controller.dart' show PinMessages;

/// Tahap Ubah PIN: PIN lama → PIN baru → konfirmasi.
enum ChangePinPhase { current, create, confirm }

@immutable
class ChangePinState {
  const ChangePinState({
    this.phase = ChangePinPhase.current,
    this.entered = '',
    this.checking = false,
    this.message,
    this.isError = false,
    this.shakeTick = 0,
    this.lockedUntil,
    this.secondsLeft = 0,
    this.saved = false,
  });

  final ChangePinPhase phase;

  /// Digit yang sudah diketik (hanya di memori).
  final String entered;

  /// Sedang cek PIN lama / simpan PIN baru.
  final bool checking;

  /// Pesan di bawah judul; null = teks bawaan tahap.
  final String? message;
  final bool isError;
  final int shakeTick;

  /// Non-null selama dikunci karena PIN lama kebanyakan salah.
  final DateTime? lockedUntil;
  final int secondsLeft;

  /// PIN baru sudah tersimpan → layar menutup diri.
  final bool saved;

  bool get isLocked => lockedUntil != null;
  bool get canType => !checking && !isLocked && !saved;

  /// "LANGKAH 1/3" dst.
  String get stepLabel => 'LANGKAH ${phase.index + 1}/${ChangePinPhase.values.length}';

  String get title => switch (phase) {
        _ when isLocked => 'Tunggu sebentar, ya',
        ChangePinPhase.current => 'Masukkan PIN lama',
        ChangePinPhase.create => 'Bikin PIN baru',
        ChangePinPhase.confirm => 'Ketik sekali lagi',
      };

  String get sub {
    if (isLocked) return 'Kebanyakan salah. Coba lagi dalam $secondsLeft detik.';
    if (checking) return phase == ChangePinPhase.current ? 'Lagi dicek…' : 'Lagi disimpan…';
    if (message != null) return message!;
    return switch (phase) {
      ChangePinPhase.current => 'Biar yakin ini beneran kamu.',
      ChangePinPhase.create => '6 angka, jangan yang gampang ditebak.',
      ChangePinPhase.confirm => 'Biar yakin nggak salah ketik.',
    };
  }

  ChangePinState copyWith({
    ChangePinPhase? phase,
    String? entered,
    bool? checking,
    String? Function()? message,
    bool? isError,
    int? shakeTick,
    DateTime? Function()? lockedUntil,
    int? secondsLeft,
    bool? saved,
  }) =>
      ChangePinState(
        phase: phase ?? this.phase,
        entered: entered ?? this.entered,
        checking: checking ?? this.checking,
        message: message != null ? message() : this.message,
        isError: isError ?? this.isError,
        shakeTick: shakeTick ?? this.shakeTick,
        lockedUntil: lockedUntil != null ? lockedUntil() : this.lockedUntil,
        secondsLeft: secondsLeft ?? this.secondsLeft,
        saved: saved ?? this.saved,
      );
}

/// Teks pesan Ubah PIN (dipakai juga di test).
abstract final class ChangePinMessages {
  static String wrongOld(int left) => 'PIN lama salah, sisa $left kesempatan';
  static const sameAsOld = 'Itu masih PIN yang lama. Pilih angka lain, ya.';
  static const saveFailed = 'Waduh, PIN baru gagal disimpan. Ketik ulang buat coba lagi, ya.';
  static const checkFailed = 'Waduh, PIN-nya gagal dicek. Coba ketik lagi, ya.';
  static const saved = 'PIN baru udah aktif! Pakai yang ini mulai sekarang.';
}

/// Logika Ubah PIN: verifikasi PIN lama lewat [PinService] (ikut hitungan
/// salah & kunci 30 dtk), PIN baru 2× ketik, lalu simpan hash + salt baru.
class ChangePinController extends AutoDisposeNotifier<ChangePinState> {
  Timer? _ticker;
  String? _oldPin;
  String? _newPin;

  PinService get _pin => ref.read(pinServiceProvider);
  DateTime _now() => ref.read(clockProvider)();

  @override
  ChangePinState build() {
    ref.onDispose(() => _ticker?.cancel());
    Future.microtask(_checkLock);
    return const ChangePinState();
  }

  Future<void> _checkLock() async {
    try {
      final lock = await _pin.lockState();
      if (lock.lockedUntil != null) _startLock(lock.lockedUntil!);
    } catch (_) {
      // Gagal baca status kunci → verify yang akan memutuskan.
    }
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

  /// Tombol back. true = layar boleh ditutup (tahap PIN lama).
  bool back() {
    if (state.checking) return false;
    switch (state.phase) {
      case ChangePinPhase.current:
        return true;
      case ChangePinPhase.create:
        _oldPin = null;
        state = state.copyWith(phase: ChangePinPhase.current, entered: '', message: () => null, isError: false);
      case ChangePinPhase.confirm:
        _newPin = null;
        state = state.copyWith(phase: ChangePinPhase.create, entered: '', message: () => null, isError: false);
    }
    return false;
  }

  Future<void> _submit(String pin) async {
    switch (state.phase) {
      case ChangePinPhase.current:
        await _verifyOld(pin);
      case ChangePinPhase.create:
        if (pin == _oldPin) {
          _error(ChangePinMessages.sameAsOld);
        } else {
          _newPin = pin;
          state = state.copyWith(phase: ChangePinPhase.confirm, entered: '');
        }
      case ChangePinPhase.confirm:
        await _save(pin);
    }
  }

  Future<void> _verifyOld(String pin) async {
    state = state.copyWith(checking: true);
    final PinVerifyResult result;
    try {
      result = await _pin.verify(pin);
    } catch (_) {
      _error(ChangePinMessages.checkFailed);
      return;
    }
    switch (result.status) {
      case PinVerifyStatus.ok:
        _oldPin = pin;
        state = state.copyWith(checking: false, entered: '', phase: ChangePinPhase.create);
      case PinVerifyStatus.wrong:
        _error(ChangePinMessages.wrongOld(result.attemptsLeft));
      case PinVerifyStatus.locked:
        state = state.copyWith(checking: false, entered: '', message: () => null, shakeTick: state.shakeTick + 1);
        _startLock(result.lockedUntil ?? _now().add(PinService.lockDuration));
      case PinVerifyStatus.noPin:
        _error(PinMessages.serviceError);
    }
  }

  Future<void> _save(String pin) async {
    if (pin != _newPin) {
      _newPin = null;
      state = state.copyWith(phase: ChangePinPhase.create);
      _error(PinMessages.mismatch);
      return;
    }
    state = state.copyWith(checking: true);
    try {
      // setPin selalu membuat salt acak baru.
      await _pin.setPin(pin);
    } catch (_) {
      _error(ChangePinMessages.saveFailed);
      return;
    }
    _oldPin = null;
    _newPin = null;
    state = state.copyWith(checking: false, entered: '', saved: true);
  }

  void _error(String message) {
    state = state.copyWith(
      checking: false,
      entered: '',
      message: () => message,
      isError: true,
      shakeTick: state.shakeTick + 1,
    );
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
      state =
          state.copyWith(lockedUntil: () => null, secondsLeft: 0, message: () => PinMessages.lockOver, isError: false);
      return;
    }
    final seconds = (left.inMilliseconds + 999) ~/ 1000;
    if (seconds != state.secondsLeft) state = state.copyWith(secondsLeft: seconds);
  }
}

final changePinControllerProvider =
    NotifierProvider.autoDispose<ChangePinController, ChangePinState>(ChangePinController.new);
