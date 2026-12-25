import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../../receipt/receipt_flow.dart' show openReceiptLabel, receiptOpener;
import '../debts_controller.dart';
import 'debt_wallet_choice.dart';
import 'payment_history.dart';

/// Bottom sheet utang: nama orang, arah, nominal, catatan, jatuh tempo
/// (opsional), Simpan. Mode ubah juga punya "Riwayat cicilan" (catat & hapus
/// cicilan) dan "Hapus catatan" (dengan konfirmasi).
///
/// Piutang hasil split struk (`receiptId` terisi) tidak bisa diubah/dihapus
/// di sini: isian diganti catatan + tombol "Buka struk"; cicilan tetap bisa.
class DebtFormSheet extends ConsumerStatefulWidget {
  const DebtFormSheet({super.key, this.debt, this.direction = DebtDirection.theyOweMe});

  /// null = catatan baru.
  final DebtView? debt;

  /// Arah awal catatan baru (ikut tab yang sedang dibuka).
  final DebtDirection direction;

  @override
  ConsumerState<DebtFormSheet> createState() => _DebtFormSheetState();
}

class _DebtFormSheetState extends ConsumerState<DebtFormSheet> {
  Debt? get _existing => widget.debt?.debt;
  late final _person = TextEditingController(text: _existing?.person ?? '');
  late final _amount = TextEditingController(text: _existing == null ? '' : '${_existing!.amount}');
  late final _note = TextEditingController(text: _existing?.note ?? '');
  late DebtDirection _direction = _existing?.direction ?? widget.direction;
  late DateTime? _due = _existing?.dueDate?.toLocal();
  late int? _walletId = _existing?.walletId;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _person.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _clearError() => _error == null ? null : setState(() => _error = null);

  Future<void> _pickDue() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('id'),
      initialDate: _due ?? today,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year + AppSize.goalDeadlineYears, 12, 31),
      helpText: 'Pilih jatuh tempo',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null && mounted) setState(() => _due = picked);
  }

  /// Terkunci menurut data terbaru: cicilan bisa dicatat/dihapus selagi sheet
  /// ini terbuka.
  bool _isLocked(DebtView? latest) => (latest ?? widget.debt)?.directionLocked ?? false;

  Future<void> _save() async {
    final existing = _existing;
    final locked = existing != null && _isLocked(ref.read(debtViewProvider(existing.id)).valueOrNull);
    final draft = DebtDraft(
      id: _existing?.id,
      person: _person.text,
      direction: locked ? existing.direction : _direction,
      amount: amountOf(_amount),
      note: _note.text,
      dueDate: _due,
      walletId: _walletId,
    );
    setState(() => _busy = true);
    final error = await ref.read(debtsControllerProvider).save(draft);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      final name = draft.person.trim();
      Navigator.of(context).pop(_existing == null ? 'Utang $name dicatat.' : 'Catatan $name disimpan.');
    }
  }

  Future<void> _delete() async {
    final d = _existing!;
    final ok = await showBrutalConfirm(
      context,
      title: 'Hapus catatan ${d.person}?',
      message: d.walletId != null
          ? 'Riwayat cicilannya ikut kehapus dan nggak bisa dibalikin lho. '
              'Saldo dompetnya juga balik seperti sebelum catatan ini dibuat.'
          : 'Riwayat cicilannya ikut kehapus dan nggak bisa dibalikin lho.',
      confirmLabel: 'Ya, hapus',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final error = await ref.read(debtsControllerProvider).delete(d.id);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop('Catatan ${d.person} dihapus.');
  }

  /// Tutup sheet lalu buka Detail Struk asal piutang ini.
  void _openReceipt(int receiptId) {
    final open = receiptOpener(context);
    Navigator.of(context).pop();
    open(receiptId);
  }

  @override
  Widget build(BuildContext context) {
    final due = _due;
    final existing = _existing;
    final receiptId = existing?.receiptId;
    if (existing != null && receiptId != null) {
      return BrutalSheet(
        title: 'Utang ${existing.person}',
        children: [
          BrutalNotice(
            key: const Key('debt-receipt-notice'),
            text: 'Piutang ini dari struk, jadi ubah atau hapusnya lewat struknya ya. '
                'Cicilan tetap bisa dicatat di sini.',
            icon: BrutalIcons.receipt,
            actionLabel: openReceiptLabel,
            onAction: () => _openReceipt(receiptId),
          ),
          const SizedBox(height: AppSpace.huge),
          PaymentHistory(debtId: existing.id),
        ],
      );
    }
    final locked = existing != null && _isLocked(ref.watch(debtViewProvider(existing.id)).valueOrNull);
    final direction = locked ? existing.direction : _direction;
    return BrutalSheet(
      title: existing == null ? 'Catat utang baru' : 'Utang ${existing.person}',
      children: [
        BrutalTextField(
          label: 'Nama orang',
          hint: 'Misal: Andi',
          controller: _person,
          maxLength: AppSize.debtPersonMaxLength,
          textInputAction: TextInputAction.next,
          onChanged: (_) => _clearError(),
        ),
        const SizedBox(height: AppSpace.section),
        const Text('Siapa yang utang?', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
          for (final (dir, label) in const [
            (DebtDirection.theyOweMe, 'Dia utang ke kamu'),
            (DebtDirection.iOwe, 'Kamu utang ke dia'),
          ])
            BrutalChip(
              label: label,
              selected: direction == dir,
              // onTap tetap ada saat terkunci supaya tanda terpilih tidak hilang.
              onTap: () => locked ? null : setState(() => _direction = dir),
            ),
        ]),
        if (locked) ...[
          const SizedBox(height: AppSpace.sm),
          const Text(
            'Hapus lalu buat ulang kalau salah arah',
            key: Key('debt-direction-locked'),
            style: AppText.caption,
          ),
        ],
        const SizedBox(height: AppSpace.section),
        AmountField(label: 'Nominal utang', controller: _amount, onChanged: _clearError),
        const SizedBox(height: AppSpace.section),
        DebtWalletChoice(
          key: const Key('debt-form-wallet'),
          label: direction == DebtDirection.theyOweMe ? 'Uang keluar dari dompet' : 'Uang masuk ke dompet',
          selectedId: _walletId,
          keepId: _existing?.walletId,
          enabled: !_busy,
          onPick: (id) => setState(() {
            _walletId = id;
            _error = null;
          }),
        ),
        const SizedBox(height: AppSpace.section),
        BrutalTextField(
          label: 'Catatan (boleh kosong)',
          hint: 'Misal: patungan tiket konser',
          controller: _note,
          maxLength: AppSize.debtNoteMaxLength,
        ),
        const SizedBox(height: AppSpace.section),
        const Text('Jatuh tempo (boleh kosong)', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        Row(children: [
          Expanded(
            child: BrutalButton(
              label: due == null ? 'Pilih tanggal' : debtDateLabel(due),
              semanticLabel: due == null ? 'Pilih jatuh tempo' : 'Jatuh tempo ${debtDateLabel(due)}, ketuk buat ganti',
              variant: BrutalButtonVariant.white,
              size: BrutalButtonSize.small,
              onPressed: _busy ? null : _pickDue,
            ),
          ),
          if (due != null) ...[
            const SizedBox(width: AppSpace.md),
            BrutalIconButton(
              icon: const BrutalIcon(BrutalIcons.close),
              label: 'Hapus jatuh tempo',
              onPressed: _busy ? null : () => setState(() => _due = null),
            ),
          ],
        ]),
        SheetError(_error),
        const SizedBox(height: AppSpace.huge),
        BrutalButton(label: 'Simpan', onPressed: _busy ? null : _save),
        if (existing != null) ...[
          const SizedBox(height: AppSpace.huge),
          PaymentHistory(debtId: existing.id),
          const SizedBox(height: AppSpace.huge),
          BrutalButton(
            label: 'Hapus catatan',
            variant: BrutalButtonVariant.danger,
            size: BrutalButtonSize.medium,
            onPressed: _busy ? null : _delete,
          ),
        ],
      ],
    );
  }
}
