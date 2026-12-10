import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_link.dart';

/// Info singkat di bawah layar (mis. "Dompet BCA diarsipkan"), opsional
/// dengan tombol aksi (mis. "Urungkan").
///
/// Dipanggil dari dalam bottom sheet / dialog ([PopupRoute]) → snackbar
/// tampil di Overlay root, DI ATAS sheet (snackbar Scaffold biasa ada di
/// belakang sheet, Q2-12). Dari layar biasa → snackbar ScaffoldMessenger.
///
/// [duration] bawaan: [AppDuration.undo] kalau ada aksi, selain itu
/// [AppDuration.snack].
void showBrutalSnack(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) {
  final hasAction = actionLabel != null && onAction != null;
  final time = duration ?? (hasAction ? AppDuration.undo : AppDuration.snack);
  if (ModalRoute.of(context) is PopupRoute) {
    showOverlaySnack(context, message, actionLabel: actionLabel, onAction: onAction, duration: time);
    return;
  }
  hideOverlaySnack();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, style: AppText.label.copyWith(color: AppColors.yellow)),
      backgroundColor: AppColors.ink,
      behavior: SnackBarBehavior.floating,
      duration: time,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile)),
      action: hasAction ? SnackBarAction(label: actionLabel, textColor: AppColors.yellow, onPressed: onAction) : null,
    ));
}

OverlayEntry? _current;

/// Snackbar di Overlay root: tampil di atas semua route (termasuk bottom
/// sheet & dialog) dan tetap tampil walau sheet ditutup. Hanya satu dalam
/// satu waktu; yang lama diganti.
void showOverlaySnack(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = AppDuration.snack,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  hideOverlaySnack();
  late final OverlayEntry entry;
  void close() {
    if (identical(_current, entry)) _current = null;
    _remove(entry);
  }

  entry = OverlayEntry(
    builder: (_) => _OverlaySnack(
      message: message,
      actionLabel: onAction == null ? null : actionLabel,
      onAction: onAction == null
          ? null
          : () {
              close();
              onAction();
            },
      duration: duration,
      onTimeout: close,
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

/// Tutup snackbar Overlay yang sedang tampil (kalau ada).
void hideOverlaySnack() {
  final e = _current;
  _current = null;
  if (e != null) _remove(e);
}

void _remove(OverlayEntry e) {
  if (!e.mounted) return;
  e.remove();
  e.dispose();
}

class _OverlaySnack extends StatefulWidget {
  const _OverlaySnack({
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.duration,
    required this.onTimeout,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onTimeout;

  @override
  State<_OverlaySnack> createState() => _OverlaySnackState();
}

class _OverlaySnackState extends State<_OverlaySnack> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, widget.onTimeout);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final action = widget.actionLabel;
    final snack = Material(
      type: MaterialType.transparency,
      child: Container(
        key: const Key('brutal-snack'),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.xs),
        constraints: const BoxConstraints(minHeight: AppSize.minTouch + 2 * AppSpace.xs),
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(AppRadius.tile),
        ),
        child: Row(children: [
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Text(widget.message, style: AppText.label.copyWith(color: AppColors.yellow)),
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: AppSpace.md),
            BrutalLink(
              label: action,
              onTap: widget.onAction!,
              style: AppText.labelHeavy.copyWith(color: AppColors.yellow),
            ),
          ],
        ]),
      ),
    );
    return Positioned(
      left: AppSpace.screenH,
      right: AppSpace.screenH,
      bottom: math.max(mq.viewInsets.bottom, mq.viewPadding.bottom) + AppSpace.xl,
      child: mq.disableAnimations
          ? snack
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: AppDuration.select,
              builder: (_, t, child) => Opacity(opacity: t, child: child),
              child: snack,
            ),
    );
  }
}
