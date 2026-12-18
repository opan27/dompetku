import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../services/backup_format.dart';
import '../../services/backup_gateways.dart';
import '../../services/backup_service.dart';
import '../../services/temp_files.dart';

/// Waktu backup terakhir yang berhasil dibagikan; null = belum pernah.
final lastBackupProvider = StreamProvider.autoDispose<DateTime?>((ref) => ref
    .watch(settingsRepositoryProvider)
    .watchInt(SettingKeys.lastBackupAt)
    .map((ms) => ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms)));

/// Validasi password backup; null = valid.
String? validateBackupPassword(String password, String confirm) {
  if (password.length < FileBackupService.minPasswordLength) {
    return 'Password minimal ${FileBackupService.minPasswordLength} karakter ya.';
  }
  if (password != confirm) return 'Password-nya belum sama. Cek lagi ya.';
  return null;
}

enum BackupBusy { creating, checking, restoring }

enum BackupStatusKind { success, info, error }

@immutable
class BackupStatus {
  const BackupStatus(this.kind, this.message);
  final BackupStatusKind kind;
  final String message;
}

@immutable
class BackupState {
  const BackupState({this.busy, this.status});
  final BackupBusy? busy;
  final BackupStatus? status;
}

/// File yang dipilih untuk dipulihkan + info header-nya.
@immutable
class PickedBackup {
  const PickedBackup(this.path, this.info);
  final String path;
  final BackupInspection info;
}

/// Alur layar Backup: buat → bagikan, pilih → cek → pulihkan.
class BackupController extends AutoDisposeNotifier<BackupState> {
  static const successCreate = 'Backup beres! Simpan filenya di tempat yang aman ya.';
  static const dismissedCreate = 'Backup nggak jadi dibagikan. Coba lagi kalau sudah siap.';
  static const successRestore = 'Data berhasil dipulihkan! Dompi udah beresin semuanya.';
  static const genericError = 'Waduh, ada yang nggak beres. Coba lagi ya.';

  @override
  BackupState build() => const BackupState();

  BackupService get _service => ref.read(backupServiceProvider);
  bool get isBusy => state.busy != null;

  /// [includePhotos] = foto struk ikut masuk file backup.
  Future<void> createAndShare({String? password, bool includePhotos = false}) async {
    if (isBusy) return;
    state = const BackupState(busy: BackupBusy.creating);
    try {
      final file = await _service.createBackup(password: password, includePhotos: includePhotos);
      final ShareOutcome outcome;
      try {
        outcome = await ref.read(shareGatewayProvider).shareFile(
              file.path,
              mimeType: BackupFormat.mimeType,
              subject: 'Backup Dompetku',
            );
      } finally {
        // File di cache app; salinan yang disimpan user ada di tujuan share.
        await ref.read(tempFilesProvider).delete(file.path);
      }
      if (outcome == ShareOutcome.dismissed) {
        state = const BackupState(status: BackupStatus(BackupStatusKind.info, dismissedCreate));
        return;
      }
      await ref
          .read(settingsRepositoryProvider)
          .setInt(SettingKeys.lastBackupAt, file.createdAt.millisecondsSinceEpoch);
      state = const BackupState(status: BackupStatus(BackupStatusKind.success, successCreate));
    } catch (e) {
      _fail(e);
    }
  }

  /// Buka pemilih file lalu cek header. null = batal atau gagal (lihat state).
  Future<PickedBackup?> pickBackup() async {
    if (isBusy) return null;
    state = const BackupState(busy: BackupBusy.checking);
    try {
      final path = await ref.read(filePickerGatewayProvider).pickFile();
      if (path == null) {
        state = const BackupState();
        return null;
      }
      final info = await _service.inspect(path);
      state = const BackupState();
      return PickedBackup(path, info);
    } catch (e) {
      _fail(e);
      return null;
    }
  }

  /// Ganti data dengan isi backup. Mengembalikan jenis error (null = sukses)
  /// supaya layar bisa minta ulang password saat [BackupError.wrongPassword].
  Future<BackupError?> restore(PickedBackup picked, {String? password}) async {
    if (isBusy) return null;
    state = const BackupState(busy: BackupBusy.restoring);
    try {
      // "Terakhir backup" milik HP ini, bukan isi file backup.
      final last = await ref.read(settingsRepositoryProvider).getInt(SettingKeys.lastBackupAt);
      await _service.restore(picked.path, password: password);
      // dbProvider sudah dibuat ulang → repository baru.
      final settings = ref.read(settingsRepositoryProvider);
      if (last != null) {
        await settings.setInt(SettingKeys.lastBackupAt, last);
      } else {
        await settings.remove(SettingKeys.lastBackupAt);
      }
      state = const BackupState(status: BackupStatus(BackupStatusKind.success, successRestore));
      return null;
    } on BackupException catch (e) {
      _fail(e);
      return e.error;
    } catch (e) {
      _fail(e);
      return BackupError.restoreFailed;
    }
  }

  void _fail(Object e) {
    debugPrint('Backup gagal: $e');
    final message = e is BackupException ? e.message : genericError;
    state = BackupState(status: BackupStatus(BackupStatusKind.error, message));
  }
}

final backupControllerProvider =
    AutoDisposeNotifierProvider<BackupController, BackupState>(BackupController.new);
