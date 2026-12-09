import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/database.dart';
import 'categories_controller.dart';
import 'widgets/category_form_sheet.dart';
import 'widgets/category_list.dart';

/// Kelola kategori (PRD §6.11): tab Keluar / Masuk, daftar yang bisa
/// diurutkan (urutan dipakai di layar Catat), tambah/ubah (nama, jenis, ikon,
/// warna) dan hapus kategori yang belum dipakai transaksi.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  static const _tabs = [
    BrutalTabItem(value: TxType.expense, label: 'Keluar', activeColor: AppColors.peach),
    BrutalTabItem(value: TxType.income, label: 'Masuk', activeColor: AppColors.mint),
  ];

  Future<void> _openForm(BuildContext context, {Category? category, required TxType type}) async {
    final message = await showBrutalSheet<String>(
      context,
      (_) => CategoryFormSheet(category: category, initialType: type),
    );
    if (message != null && context.mounted) showBrutalSnack(context, message);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = ref.watch(categoriesTabProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.screenH, AppSpace.big, AppSpace.screenH, AppSpace.section),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BrutalScreenHeader(title: 'Kategori'),
                  const SizedBox(height: AppSpace.xxl),
                  BrutalTabs<TxType>(
                    items: _tabs,
                    value: type,
                    onChanged: (t) => ref.read(categoriesTabProvider.notifier).state = t,
                  ),
                  const SizedBox(height: AppSpace.lg),
                  const Text('Tahan & geser ⠿ buat ngatur urutan di layar Catat.', style: AppText.caption),
                ],
              ),
            ),
            Expanded(
              child: CategoryList(
                key: ValueKey(type),
                type: type,
                onEdit: (c) => _openForm(context, category: c, type: c.type),
                footer: Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xs),
                  child: BrutalDashedButton(
                    label: 'Tambah kategori',
                    onPressed: () => _openForm(context, type: type),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
