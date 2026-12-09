import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import 'add_controller.dart';
import 'widgets/add_actions.dart';
import 'widgets/amount_card.dart';
import 'widgets/category_row.dart';
import 'widgets/date_note_row.dart';
import 'widgets/wallet_pill_row.dart';

/// Catat transaksi (PRD §6.4, docs/design/03-catat.html).
/// [txId] null = catat baru; diisi = edit transaksi (`/add?id=12`).
/// [initialType] & [walletId] = isian awal catat baru (`/add?type=income&wallet=3`).
class AddScreen extends ConsumerWidget {
  const AddScreen({super.key, this.txId, this.initialType, this.walletId});

  final int? txId;
  final TxType? initialType;
  final int? walletId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final args = AddArgs(txId: txId, type: initialType, walletId: walletId);
    final async = ref.watch(addControllerProvider(args));
    final title = txId == null ? 'Catat transaksi' : 'Edit transaksi';
    return Scaffold(
      body: SafeArea(
        child: switch (async) {
          AsyncData(:final value) when !value.notFound => _AddForm(args: args, state: value, title: title),
          AsyncData() => _Message(title: title, text: 'Transaksinya sudah nggak ada. Mungkin udah dihapus.'),
          AsyncError() => _Message(title: title, text: 'Waduh, transaksinya gagal dibuka. Coba lagi ya.'),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

class _AddForm extends ConsumerWidget {
  const _AddForm({required this.args, required this.state, required this.title});

  final AddArgs args;
  final AddState state;
  final String title;

  static const _types = [
    BrutalTabItem(value: TxType.expense, label: 'Keluar', activeColor: AppColors.peach),
    BrutalTabItem(value: TxType.income, label: 'Masuk', activeColor: AppColors.mint),
    BrutalTabItem(value: TxType.transfer, label: 'Transfer', activeColor: AppColors.sky),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.read(addControllerProvider(args).notifier);
    final s = state;
    final wallets = ref.watch(walletChoicesProvider(s.walletKeep)).valueOrNull ?? const <WalletWithBalance>[];
    final today = ref.watch(todayProvider);

    Widget pad(Widget child) =>
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.screenH), child: child);
    const gap = SizedBox(height: AppSpace.section);

    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpace.big, bottom: AppSpace.huge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                pad(BrutalScreenHeader(
                  title: title,
                  onBack: () => closeAddScreen(context),
                  trailing: s.isEdit
                      ? BrutalIconButton(
                          icon: const Icon(Icons.delete_outline),
                          label: 'Hapus transaksi',
                          color: AppColors.peach,
                          onPressed: s.saving ? null : () => deleteAdd(context, ref, args),
                        )
                      : null,
                )),
                gap,
                pad(BrutalTabs<TxType>(items: _types, value: s.type, onChanged: c.setType)),
                gap,
                pad(AmountCard(
                  amount: s.amount,
                  type: s.type,
                  onScan: () => showAddSnack(ScaffoldMessenger.of(context), 'Scan struk segera hadir, sabar ya!'),
                )),
                gap,
                if (s.isTransfer) ...[
                  WalletPillRow(
                    key: const Key('add-from-wallets'),
                    label: 'Dari',
                    wallets: wallets,
                    selectedId: s.walletId,
                    onPick: c.pickWallet,
                  ),
                  const SizedBox(height: AppSpace.md),
                  WalletPillRow(
                    key: const Key('add-to-wallets'),
                    label: 'Ke',
                    // Dompet asal tidak ditawarkan sebagai tujuan.
                    wallets: [for (final w in wallets) if (w.id != s.walletId) w],
                    selectedId: s.toWalletId,
                    onPick: c.pickToWallet,
                    emptyText: 'Belum ada dompet lain buat tujuan.',
                  ),
                ] else ...[
                  CategoryRow(type: s.type, selectedId: s.categoryId, onPick: c.pickCategory),
                  const SizedBox(height: AppSpace.md),
                  WalletPillRow(
                    key: const Key('add-wallets'),
                    wallets: wallets,
                    selectedId: s.walletId,
                    onPick: c.pickWallet,
                  ),
                ],
                const SizedBox(height: AppSpace.md),
                pad(DateNoteRow(
                  dateLabel: addDateLabel(s.date, today),
                  onPickDate: () => pickAddDate(context, ref, args, s.date),
                  timeLabel: addTimeLabel(s.date),
                  onPickTime: () => pickAddTime(context, ref, args, s.date),
                  initialNote: s.note,
                  onNoteChanged: c.setNote,
                )),
                const Spacer(),
                gap,
                pad(Keypad(onDigits: c.addDigits, onBackspace: c.backspace)),
                gap,
                pad(BrutalButton(
                  label: s.saving ? 'Menyimpan…' : 'Simpan',
                  onPressed: s.canSave ? () => saveAdd(context, ref, args) : null,
                )),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Pesan pengganti form (transaksi tidak ketemu / gagal dimuat).
class _Message extends StatelessWidget {
  const _Message({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: AppSpace.screen,
      children: [
        BrutalScreenHeader(title: title, onBack: () => closeAddScreen(context)),
        const SizedBox(height: AppSpace.huge * 2),
        const Center(child: DompiMascot(mood: DompiMood.panic, size: AppSize.dompiAlert)),
        const SizedBox(height: AppSpace.section),
        Center(child: SpeechBubble(child: Text(text, style: AppText.bubble, textAlign: TextAlign.center))),
      ],
    );
  }
}
