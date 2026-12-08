import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/database.dart';
import '../../data/providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallets = ref.watch(walletBalancesProvider).valueOrNull ?? [];
    final recent = ref.watch(recentTxProvider).valueOrNull ?? [];
    final total = wallets.fold<int>(0, (s, w) => s + w.balance);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.screenH, AppSpace.section, AppSpace.screenH, 120),
          children: [
            Text('dompetku', style: AppText.title.copyWith(color: AppColors.green, letterSpacing: -1)),
            const SizedBox(height: AppSpace.section),

            // Kartu saldo
            BrutalBox(
              color: AppColors.yellow,
              radius: AppRadius.hero,
              shadow: AppShadow.xl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total saldo', style: AppText.body),
                  const SizedBox(height: AppSpace.xs),
                  Text(rupiah(total), style: AppText.amountL),
                ],
              ),
            ).animate().fadeIn().slideY(begin: 0.1),
            const SizedBox(height: AppSpace.section),

            // Dompet
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: wallets.length,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpace.xl),
                itemBuilder: (_, i) {
                  final w = wallets[i];
                  return SizedBox(
                    width: 140,
                    child: BrutalBox(
                      color: colorFromHex(w.color),
                      shadow: AppShadow.m,
                      radius: AppRadius.categoryTile,
                      padding: const EdgeInsets.all(AppSpace.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(w.name, style: AppText.body),
                          Text(rupiah(w.balance), style: AppText.body.copyWith(fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                  ).animate(delay: (80 * i).ms).fadeIn().slideX(begin: 0.2);
                },
              ),
            ),
            const SizedBox(height: AppSpace.big),

            const Text('Transaksi terakhir', style: AppText.section),
            const SizedBox(height: AppSpace.lg),
            BrutalBox(
              shadow: AppShadow.l,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl, vertical: AppSpace.xs),
              child: recent.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(AppSpace.big),
                      child: Text('Belum ada transaksi. Tekan + buat mulai catat!', style: AppText.bodyMed),
                    )
                  : Column(children: recent.map((t) => _TxRow(t)).toList()),
            ),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: BrutalIconButton(
        label: 'Catat transaksi',
        color: AppColors.green,
        size: 64,
        radius: AppRadius.navCenter,
        border: AppStroke.thick,
        shadow: AppShadow.lPlus,
        onPressed: () => context.push('/add'),
        icon: const BrutalIcon(BrutalIcons.plus, size: 32, color: AppColors.onGreen, strokeWidth: 3),
      ),
    );
  }
}

class _TxRow extends StatelessWidget {
  const _TxRow(this.v);
  final TxView v;

  @override
  Widget build(BuildContext context) {
    final t = v.tx;
    final isIn = t.type == TxType.income;
    final amount = isIn ? t.amount : -t.amount;
    final name = t.note.isNotEmpty ? t.note : (v.category?.name ?? 'Transfer');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
      child: Row(
        children: [
          BrutalBox(
            width: 40,
            height: 40,
            color: v.category != null ? colorFromHex(v.category!.color) : AppColors.sky,
            radius: AppRadius.pinBox,
            border: AppStroke.thin,
            shadow: AppShadow.none,
            padding: EdgeInsets.zero,
            alignment: Alignment.center,
            child: Text(name.substring(0, 1).toUpperCase(), style: AppText.chip),
          ),
          const SizedBox(width: AppSpace.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: AppText.body),
                Text('${v.wallet.name} · ${DateFormat('d MMM, HH.mm', 'id').format(t.date)}',
                    style: AppText.caption),
              ],
            ),
          ),
          Text(rupiah(amount, sign: true),
              style: AppText.body.copyWith(fontWeight: FontWeight.w900, color: isIn ? AppColors.green : AppColors.ink)),
        ],
      ),
    );
  }
}
