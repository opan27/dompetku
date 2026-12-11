// Antrean kartu "Catat transaksi ini?" (draft dari clipboard / Share Sheet).
// CaptureService memancarkan id draft baru; id ditampung di sini sampai
// shell aplikasi (bukan layar PIN/intro) siap menawarkannya ke user.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart' show NotifDraftView;
import '../../services/capture/capture_service.dart' show captureMessagesProvider, captureServiceProvider;

/// Id draft clipboard/share yang belum ditawarkan, urut kedatangan.
final capturePromptQueueProvider = NotifierProvider<CapturePromptQueue, List<int>>(CapturePromptQueue.new);

class CapturePromptQueue extends Notifier<List<int>> {
  @override
  List<int> build() {
    final StreamSubscription<int> sub = ref.watch(captureServiceProvider).newDrafts.listen(add);
    ref.onDispose(sub.cancel);
    return const [];
  }

  /// Masukkan id draft (duplikat diabaikan).
  void add(int id) {
    if (!state.contains(id)) state = [...state, id];
  }

  /// Ambil draft pertama di antrean yang sudah ada di daftar [pending]
  /// lalu keluarkan dari antrean; null kalau belum ada yang siap.
  NotifDraftView? takeReady(List<NotifDraftView> pending) {
    final pick = pickPrompt(state, pending);
    if (!_sameList(pick.rest, state)) state = pick.rest;
    return pick.show;
  }

  static bool _sameList(List<int> a, List<int> b) =>
      a.length == b.length && Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);
}

/// Pilih draft antrean yang siap ditampilkan.
///
/// Id yang belum ada di [pending] tetap ditunggu (stream DB mungkin belum
/// menyusul), kecuali sudah ada draft pending dengan id lebih besar: berarti
/// draft itu sudah diproses (disimpan/diabaikan) → dibuang dari antrean.
({NotifDraftView? show, List<int> rest}) pickPrompt(List<int> queue, List<NotifDraftView> pending) {
  final byId = {for (final v in pending) v.id: v};
  final maxPending = pending.isEmpty ? null : pending.map((v) => v.id).reduce((a, b) => a > b ? a : b);
  NotifDraftView? show;
  final rest = <int>[];
  for (final id in queue) {
    final view = byId[id];
    if (show == null && view != null) {
      show = view;
    } else if (view != null || maxPending == null || id > maxPending) {
      rest.add(id);
    }
  }
  return (show: show, rest: rest);
}

/// Pesan Share yang belum ditampilkan (mis. "bukan transaksi"). Ditampung
/// supaya tidak hilang kalau datang sebelum shell terpasang (cold start /
/// masih terkunci); shell menampilkannya lalu mengosongkan antrean.
final captureMessageQueueProvider = NotifierProvider<CaptureMessageQueue, List<String>>(CaptureMessageQueue.new);

class CaptureMessageQueue extends Notifier<List<String>> {
  @override
  List<String> build() {
    ref.listen(captureMessagesProvider, (_, next) {
      final m = next.valueOrNull;
      if (m != null) state = [...state, m];
    });
    return const [];
  }

  /// Ambil semua pesan yang menunggu lalu kosongkan antrean.
  List<String> takeAll() {
    final all = state;
    if (all.isNotEmpty) state = const [];
    return all;
  }
}
