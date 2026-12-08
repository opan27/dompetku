import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../home/home_screen.dart' show hex;

class AddScreen extends ConsumerStatefulWidget {
  const AddScreen({super.key});

  @override
  ConsumerState<AddScreen> createState() => _AddScreenState();
}

class _AddScreenState extends ConsumerState<AddScreen> {
  TxType _type = TxType.expense;
  String _amount = '0';
  int? _catId;
  int? _walletId;
  final _note = TextEditingController();

  void _press(String k) {
    setState(() {
      if (k == 'del') {
        _amount = _amount.length > 1 ? _amount.substring(0, _amount.length - 1) : '0';
      } else if (_amount.length < 11) {
        _amount = _amount == '0' ? (k == '000' ? '0' : k) : _amount + k;
      }
    });
  }

  Future<void> _save() async {
    final amt = int.parse(_amount);
    if (amt == 0 || _walletId == null) return;
    await ref.read(dbProvider).addTransaction(TransactionsCompanion.insert(
          type: _type,
          amount: amt,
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
      appBar: AppBar(
        backgroundColor: C.bg,
        title: const Text('Catat transaksi', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Jenis transaksi
              SegmentedButton<TxType>(
                segments: const [
                  ButtonSegment(value: TxType.expense, label: Text('Keluar')),
                  ButtonSegment(value: TxType.income, label: Text('Masuk')),
                  ButtonSegment(value: TxType.transfer, label: Text('Transfer')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
              const SizedBox(height: 16),
              BrutalBox(
                child: Text(rupiah(int.parse(_amount)),
                    style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: -1)),
              ),
              const SizedBox(height: 16),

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
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _catId = c.id),
                          child: BrutalBox(
                            color: on ? C.yellow : hex(c.color),
                            radius: 14,
                            border: 2.5,
                            shadow: on ? 4 : 0,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 12),

              // Dompet
              Wrap(
                spacing: 8,
                children: wallets.map((w) {
                  final on = w.id == _walletId;
                  return ChoiceChip(
                    label: Text(w.name),
                    selected: on,
                    onSelected: (_) => setState(() => _walletId = w.id),
                    side: const BorderSide(color: C.ink, width: 2),
                    selectedColor: C.ink,
                    labelStyle: TextStyle(fontWeight: FontWeight.w800, color: on ? C.yellow : C.ink),
                  );
                }).toList(),
              ),
              TextField(
                controller: _note,
                decoration: const InputDecoration(hintText: 'Catatan (opsional)'),
              ),
              const Spacer(),

              // Keypad
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.4,
                physics: const NeverScrollableScrollPhysics(),
                children: ['1', '2', '3', '4', '5', '6', '7', '8', '9', '000', '0', 'del']
                    .map((k) => BrutalButton(
                          color: k == 'del' ? C.peach : Colors.white,
                          shadow: 3,
                          height: 48,
                          onTap: () => _press(k),
                          child: k == 'del'
                              ? const Icon(Icons.backspace_outlined, color: C.ink)
                              : Text(k, style: const TextStyle(fontSize: 20)),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 16),
              BrutalButton(onTap: _save, child: const Text('Simpan')),
            ],
          ),
        ),
      ),
    );
  }
}
