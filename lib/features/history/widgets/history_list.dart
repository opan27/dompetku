import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_router.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart' show Transaction;
import '../../../data/providers.dart';
import '../../add/add_controller.dart' show undoDelete, undoFailedMessage;
import '../../receipt/receipt_flow.dart' show showReceiptLinkedSnack;
import '../history_controller.dart';
import 'history_day_section.dart';

/// Jarak sisa gulir (px) sebelum halaman berikutnya dimuat.
const _loadMoreExtent = 400.0;

/// Daftar per hari + lazy load + kosong/gagal.
class HistoryList extends ConsumerWidget {
  const HistoryList({super.key, required this.walletArg});

  final int? walletArg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(historyDaysProvider(walletArg));
    final days = async.valueOrNull;
    final hasMore = ref.watch(historyHasMoreProvider(walletArg));
    final hidden = ref.watch(hideBalanceProvider).valueOrNull ?? true;
    final c = ref.read(historyControllerProvider(walletArg).notifier);
    void loadMore() => c.loadMore(ref.read(historyRawProvider(walletArg)).valueOrNull?.length ?? 0);

    if (days == null) {
      return async.hasError
          ? const _Message(text: 'Waduh, riwayat gagal dimuat. Coba buka lagi ya.')
          : const SizedBox.shrink();
    }
    if (days.isEmpty) {
      final emptyAll = ref.watch(historyEmptyAllProvider).valueOrNull ?? false;
      return emptyAll
          ? const _Message(
              title: 'Belum ada transaksi nih',
              text: 'Yuk catat jajan pertamamu, nanti semuanya muncul di sini!',
            )
          : const _Message(title: 'Nggak ketemu', text: 'Coba kata kunci atau filter lain ya.');
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (hasMore && n.metrics.extentAfter < _loadMoreExtent) loadMore();
        return false;
      },
      child: ListView.separated(
        key: const Key('history-list'),
        padding: const EdgeInsets.fromLTRB(AppSpace.screenH, AppSpace.xs, AppSpace.screenH, AppSpace.huge),
        itemCount: days.length + (hasMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: AppSpace.section),
        itemBuilder: (context, i) {
          if (i == days.length) return _LoadMore(onTap: loadMore);
          return HistoryDaySection(
            key: ValueKey(days[i].day),
            day: days[i],
            hidden: hidden,
            onTap: (id) => context.push(AppRoutes.edit(id)),
            onOpenReceipt: (id) => context.push(AppRoutes.receipt(id)),
            onOpenDebts: () => context.push(AppRoutes.debts),
            onDelete: (id) => _delete(context, ref, id),
          );
        },
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, int id) async {
    final messenger = ScaffoldMessenger.of(context);
    final c = ref.read(historyControllerProvider(walletArg).notifier);
    // Repository ditangkap dulu: Urungkan tetap jalan walau layar sudah ditutup.
    final repo = ref.read(transactionRepositoryProvider);
    final Transaction? deleted;
    try {
      deleted = await c.delete(id);
    } on ReceiptLinkedException catch (e) {
      // Penjaga terakhir dari repository: transaksi bagian dari struk.
      if (context.mounted) showReceiptLinkedSnack(context, e.receiptId, message: e.message);
      return;
    } catch (_) {
      // Controller sudah memunculkan barisnya lagi.
      _snack(messenger, 'Waduh, gagal hapus. Coba lagi ya.');
      return;
    }
    if (deleted == null) return;
    final tx = deleted;
    _snack(
      messenger,
      'Transaksi dihapus.',
      duration: AppDuration.undo,
      action: SnackBarAction(
        label: 'Urungkan',
        textColor: AppColors.yellow,
        onPressed: () async {
          final ok = context.mounted ? await c.undo(tx) : await undoDelete(repo, tx);
          if (!ok) _snack(messenger, undoFailedMessage);
        },
      ),
    );
  }

  void _snack(ScaffoldMessengerState messenger, String text,
      {Duration duration = AppDuration.snack, SnackBarAction? action}) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text, style: AppText.labelHeavy.copyWith(color: AppColors.surface)),
        duration: duration,
        behavior: SnackBarBehavior.floating,
        action: action,
      ));
  }
}

/// Footer saat masih ada halaman berikutnya (juga bisa ditekan).
class _LoadMore extends StatelessWidget {
  const _LoadMore({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
        child: BrutalLink(label: 'Muat lebih banyak', semanticLabel: 'Muat transaksi lebih lama', onTap: onTap),
      );
}

class _Message extends StatelessWidget {
  const _Message({this.title, required this.text});

  final String? title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.screenH, AppSpace.huge, AppSpace.screenH, AppSpace.huge),
      children: [
        const DompiMascot(mood: DompiMood.happy, size: AppSize.dompiSmall, excludeFromSemantics: true),
        const SizedBox(height: AppSpace.lg),
        if (title != null) Text(title!, style: AppText.cardTitle, textAlign: TextAlign.center),
        const SizedBox(height: AppSpace.xs),
        Text(text, style: AppText.hint, textAlign: TextAlign.center),
      ],
    );
  }
}
