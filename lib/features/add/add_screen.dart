import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../services/ocr/receipt_scanner.dart' show receiptScannerProvider;
import 'add_controller.dart';
import 'widgets/add_actions.dart';
import 'widgets/add_compact_header.dart';
import 'widgets/amount_card.dart';
import 'widgets/category_row.dart';
import 'widgets/date_note_row.dart';
import 'widgets/scan_flow.dart';
import 'widgets/wallet_pill_row.dart';

/// Catat transaksi (PRD §6.4, docs/design/03-catat.html).
/// [txId] null = catat baru; diisi = edit transaksi (`/add?id=12`).
/// [initialType], [walletId], [toWalletId] = isian awal catat baru
/// (`/add?type=income&wallet=3`, `/add?type=transfer&to=5`); [autoScan] =
/// langsung buka scan struk (`/add?scan=1`).
class AddScreen extends ConsumerWidget {
  const AddScreen({super.key, this.txId, this.initialType, this.walletId, this.toWalletId, this.autoScan = false});

  final int? txId;
  final TxType? initialType;
  final int? walletId;
  final int? toWalletId;
  final bool autoScan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final args = AddArgs(txId: txId, type: initialType, walletId: walletId, toWalletId: toWalletId);
    final async = ref.watch(addControllerProvider(args));
    final title = txId == null ? 'Catat transaksi' : 'Edit transaksi';
    return Scaffold(
      body: SafeArea(
        child: switch (async) {
          AsyncData(:final value) when !value.notFound => AutoScan(
              args: args,
              enabled: autoScan && txId == null,
              child: _AddForm(args: args, state: value, title: title),
            ),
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
    final canScan = !s.isEdit && ref.watch(receiptScannerProvider).isSupported;

    Widget pad(Widget child) =>
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.screenH), child: child);
    const gap = SizedBox(height: AppSpace.md);
    const rowGap = SizedBox(height: AppSpace.xs);

    // Satu layar tanpa scroll: bagian atas berukuran tetap, keypad mengisi
    // sisa tinggi, Simpan selalu di bawah (di dalam SafeArea dari Scaffold).
    // Teks sistem yang besar dibatasi supaya tetap muat.
    final delete = s.isEdit
        ? BrutalIconButton(
            icon: const Icon(Icons.delete_outline),
            label: 'Hapus transaksi',
            color: AppColors.peach,
            onPressed: s.saving ? null : () => deleteAdd(context, ref, args),
          )
        : null;
    final tabs = BrutalTabs<TxType>(items: _types, value: s.type, onChanged: c.setType);

    // Satu layar tanpa scroll: bagian atas berukuran tetap, keypad mengisi
    // sisa tinggi, Simpan selalu di bawah (di dalam SafeArea dari Scaffold).
    // Teks sistem yang besar dibatasi supaya tetap muat.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: AppSize.addTextScaleMax,
      child: LayoutBuilder(builder: (context, box) {
        // Layar pendek (mis. 360×640 dengan status bar & tombol navigasi):
        // tab naik ke baris header supaya keypad tetap muat.
        final compact = box.maxHeight < AppSize.addCompactHeight;
        return Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? AppSpace.xs : AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (compact)
                pad(AddCompactHeader(title: title, onBack: () => closeAddScreen(context), tabs: tabs, trailing: delete))
              else ...[
                pad(BrutalScreenHeader(title: title, onBack: () => closeAddScreen(context), trailing: delete)),
                gap,
                pad(tabs),
              ],
              gap,
              pad(AmountCard(
                amount: s.amount,
                type: s.type,
                onScan: canScan ? () => scanReceiptFlow(context, ref, args) : null,
                // Ada di kedua flavor (lite & full); hanya untuk catat baru.
                onPaste: s.isEdit ? null : () => pasteCaptureFlow(context, ref, args),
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
                rowGap,
                WalletPillRow(
                  key: const Key('add-to-wallets'),
                  label: 'Ke',
                  // Dompet asal tidak ditawarkan sebagai tujuan.
                  wallets: [
                    for (final w in wallets)
                      if (w.id != s.walletId) w
                  ],
                  selectedId: s.toWalletId,
                  onPick: c.pickToWallet,
                  emptyText: 'Belum ada dompet lain buat tujuan.',
                ),
              ] else ...[
                CategoryRow(type: s.type, selectedId: s.categoryId, onPick: c.pickCategory),
                rowGap,
                WalletPillRow(
                  key: const Key('add-wallets'),
                  wallets: wallets,
                  selectedId: s.walletId,
                  onPick: c.pickWallet,
                ),
              ],
              rowGap,
              pad(DateNoteRow(
                dateLabel: addDateLabel(s.date, today),
                onPickDate: () => pickAddDate(context, ref, args, s.date),
                timeLabel: addTimeLabel(s.date),
                onPickTime: () => pickAddTime(context, ref, args, s.date),
                note: s.note,
                onEditNote: () => editAddNote(context, ref, args, s.note),
              )),
              gap,
              Expanded(child: pad(AddKeypad(onDigits: c.addDigits, onBackspace: c.backspace))),
              gap,
              pad(BrutalButton(
                label: s.saving ? 'Menyimpan…' : 'Simpan',
                size: BrutalButtonSize.medium,
                onPressed: s.canSave ? () => saveAdd(context, ref, args) : null,
              )),
            ],
          ),
        );
      }),
    );
  }
}

/// Keypad nominal yang mengisi sisa tinggi: tinggi tombol fleksibel
/// [AppSize.keyAmountMin]–[AppSize.keyAmountMax], menempel ke bawah.
class AddKeypad extends StatelessWidget {
  const AddKeypad({super.key, required this.onDigits, required this.onBackspace});

  final ValueChanged<String> onDigits;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      // 4 baris + 3 jarak + ruang bayangan baris terakhir.
      final avail = box.maxHeight - AppShadow.m;
      final h = ((avail - 3 * AppSpace.md) / 4).clamp(AppSize.keyAmountMin, AppSize.keyAmountMax);
      // Tombol < 44 tetap punya area sentuh 44: jaraknya yang dikurangi.
      final gap = ((avail - 4 * keypadRowHeight(h)) / 3).clamp(0.0, AppSpace.md);
      return Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppShadow.m),
          child: Keypad(onDigits: onDigits, onBackspace: onBackspace, keyHeight: h, gap: gap),
        ),
      );
    });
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
