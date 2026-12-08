import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/database.dart';
import '../../data/providers.dart';

class AddScreen extends ConsumerStatefulWidget {
  const AddScreen({super.key, this.txId});

  /// Diisi saat edit (`/add?id=12`); null = catat baru. Mode edit menyusul di T-13.
  final int? txId;

  @override
  ConsumerState<AddScreen> createState() => _AddScreenState();
}

class _AddScreenState extends ConsumerState<AddScreen> {
  TxType _type = TxType.expense;
  int _amount = 0; // rupiah
  int? _catId;
  int? _walletId;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_amount == 0 || _walletId == null) return;
    await ref.read(dbProvider).addTransaction(TransactionsCompanion.insert(
          type: _type,
          amount: _amount,
          walletId: _walletId!,
          categoryId: Value(_type == TxType.transfer ? null : _catId),
          note: Value(_note.text.trim()),
          date: DateTime.now(),
        ));
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final cats = ref.watch(expenseCategoriesProvider).valueOrNull ?? [];
    final wallets = ref.watch(walletBalancesProvider).valueOrNull ?? [];
    _walletId ??= wallets.isNotEmpty ? wallets.first.id : null;
    _catId ??= cats.isNotEmpty ? cats.first.id : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Catat transaksi')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.screenH, AppSpace.md, AppSpace.screenH, AppSpace.huge),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Jenis transaksi
              BrutalTabs<TxType>(
                items: const [
                  BrutalTabItem(value: TxType.expense, label: 'Keluar', activeColor: AppColors.peach),
                  BrutalTabItem(value: TxType.income, label: 'Masuk', activeColor: AppColors.mint),
                  BrutalTabItem(value: TxType.transfer, label: 'Transfer', activeColor: AppColors.sky),
                ],
                value: _type,
                onChanged: (t) => setState(() => _type = t),
              ),
              const SizedBox(height: AppSpace.section),
              BrutalBox(
                child: Text(rupiah(_amount), style: AppText.amountXL),
              ),
              const SizedBox(height: AppSpace.section),

              // Kategori
              if (_type == TxType.expense)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    children: cats.map((c) {
                      final on = c.id == _catId;
                      return Padding(
                        padding: const EdgeInsets.only(right: AppSpace.md),
                        child: Semantics(
                          button: true,
                          selected: on,
                          child: GestureDetector(
                            onTap: () => setState(() => _catId = c.id),
                            child: BrutalBox(
                              color: on ? AppColors.yellow : colorFromHex(c.color),
                              radius: AppRadius.tile,
                              border: AppStroke.medium,
                              shadow: on ? AppShadow.l : AppShadow.none,
                              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl, vertical: AppSpace.lg),
                              child: Text(c.name, style: AppText.body),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: AppSpace.xl),

              // Dompet
              Wrap(
                spacing: AppSpace.md,
                children: wallets
                    .map((w) => BrutalChip(
                          label: w.name,
                          selected: w.id == _walletId,
                          onTap: () => setState(() => _walletId = w.id),
                        ))
                    .toList(),
              ),
              const SizedBox(height: AppSpace.xl),
              BrutalTextField(controller: _note, hint: 'Catatan (opsional)'),
              const Spacer(),

              Keypad(
                onDigits: (d) => setState(() => _amount = applyAmountDigits(_amount, d)),
                onBackspace: () => setState(() => _amount = removeAmountDigit(_amount)),
              ),
              const SizedBox(height: AppSpace.section),
              BrutalButton(label: 'Simpan', onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
