// Jembatan clipboard & Share Sheet (PRD §7.2). Android: MethodChannel
// `dompetku/capture` (Kotlin CaptureBridge + ShareReceiverActivity, tanpa
// plugin). iOS/test: clipboard lewat `Clipboard` Flutter, tanpa Share.
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Info clipboard TANPA membaca isinya.
class ClipboardPeek {
  const ClipboardPeek({required this.hasText, this.stamp, this.sensitive = false});

  final bool hasText;

  /// Penanda isi clipboard (Android 8+: waktu salin, ms). Sama dengan yang
  /// terakhir dilihat → isi tidak perlu dibaca. null = tidak diketahui.
  final int? stamp;

  /// Ditandai sensitif oleh pengirim (Android 13+, mis. password) → jangan dibaca.
  final bool sensitive;
}

enum SharedItemType { text, image, error }

/// Satu item yang dibagikan ke Dompetku lewat Share Sheet.
class SharedItem {
  const SharedItem.text(String this.text)
      : type = SharedItemType.text,
        path = null;
  const SharedItem.image(String this.path)
      : type = SharedItemType.image,
        text = null;
  const SharedItem.error()
      : type = SharedItemType.error,
        text = null,
        path = null;

  factory SharedItem.fromMap(Map<Object?, Object?> m) {
    final text = m['text'] as String?;
    final path = m['path'] as String?;
    return switch (m['type']) {
      'text' when text != null => SharedItem.text(text),
      'image' when path != null => SharedItem.image(path),
      _ => const SharedItem.error(),
    };
  }

  final SharedItemType type;

  /// Isi teks ([SharedItemType.text]).
  final String? text;

  /// Salinan gambar di cache app (`dompetku_share_*`) — hapus setelah dibaca.
  final String? path;
}

abstract interface class CapturePlatform {
  /// Info clipboard; null = tidak bisa dicek sekarang (mis. app tidak fokus).
  Future<ClipboardPeek?> peekClipboard();

  /// Isi teks clipboard; null kalau kosong / bukan teks / ditolak sistem.
  Future<String?> readClipboardText();

  /// Ambil & kosongkan antrean item Share Sheet.
  Future<List<SharedItem>> takeShares();

  /// "Ping" ada item Share baru selagi app hidup.
  Stream<void> get onShare;
}

/// Android: lewat CaptureBridge (Kotlin).
class MethodChannelCapturePlatform implements CapturePlatform {
  MethodChannelCapturePlatform({MethodChannel? channel, EventChannel? events})
      : _channel = channel ?? const MethodChannel('dompetku/capture'),
        _events = events ?? const EventChannel('dompetku/capture/events');

  final MethodChannel _channel;
  final EventChannel _events;
  Stream<void>? _stream;

  @override
  Future<ClipboardPeek?> peekClipboard() async {
    final m = await _channel.invokeMapMethod<Object?, Object?>('clipboardPeek');
    if (m == null) return null;
    return ClipboardPeek(
      hasText: m['hasText'] as bool? ?? false,
      stamp: (m['stamp'] as num?)?.toInt(),
      sensitive: m['sensitive'] as bool? ?? false,
    );
  }

  @override
  Future<String?> readClipboardText() => _channel.invokeMethod<String>('clipboardRead');

  @override
  Future<List<SharedItem>> takeShares() async {
    final list = await _channel.invokeListMethod<Map<Object?, Object?>>('takeShares') ?? const [];
    return [for (final m in list) SharedItem.fromMap(m)];
  }

  @override
  Stream<void> get onShare => _stream ??= _events.receiveBroadcastStream().map<void>((_) {}).asBroadcastStream();
}

/// iOS / desktop / test: clipboard Flutter, tanpa Share Sheet. `hasStrings`
/// dulu supaya iOS tidak menampilkan banner tempel kalau clipboard kosong.
class FlutterClipboardCapturePlatform implements CapturePlatform {
  const FlutterClipboardCapturePlatform();

  @override
  Future<ClipboardPeek?> peekClipboard() async => ClipboardPeek(hasText: await Clipboard.hasStrings());

  @override
  Future<String?> readClipboardText() async => (await Clipboard.getData(Clipboard.kTextPlain))?.text;

  @override
  Future<List<SharedItem>> takeShares() async => const [];

  @override
  Stream<void> get onShare => const Stream.empty();
}

/// Override di test dengan platform palsu.
final capturePlatformProvider = Provider<CapturePlatform>((ref) {
  if (!kIsWeb && Platform.isAndroid) return MethodChannelCapturePlatform();
  return const FlutterClipboardCapturePlatform();
});
