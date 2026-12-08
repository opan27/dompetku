import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';

Color hex(String h) => Color(int.parse('FF${h.replaceFirst('#', '')}', radix: 16));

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
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 120),
          children: [
            const Text('dompetku',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: C.green)),
            const SizedBox(height: 16),

            // Kartu saldo
            BrutalBox(
              color: C.yellow,
              radius: 24,
              shadow: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total saldo', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(rupiah(total),
                      style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1)),
                ],
              ),
            ).animate().fadeIn().slideY(begin: 0.1),
            const SizedBox(height: 16),

            // Dompet
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: wallets.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final w = wallets[i];
                  return SizedBox(
                    width: 140,
                    child: BrutalBox(
                      color: hex(w.color),
                      shadow: 3,
                      radius: 18,
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(w.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                          Text(rupiah(w.balance),
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                        ],
                      ),
                    ),
                  ).animate(delay: (80 * i).ms).fadeIn().slideX(begin: 0.2);
                },
              ),
            ),
            const SizedBox(height: 20),

            const Text('Transaksi terakhir',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            BrutalBox(
              shadow: 4,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: recent.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Belum ada transaksi. Tekan + buat mulai catat!',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    )
                  : Column(children: recent.map((t) => _TxRow(t)).toList()),
            ),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: SizedBox(
        width: 68,
        child: BrutalButton(
          height: 64,
          radius: 20,
          onTap: () => context.push('/add'),
          child: const Icon(Icons.add, color: Colors.white, size: 32),
        ),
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
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: v.category != null ? hex(v.category!.color) : C.sky,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.ink, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(name.substring(0, 1).toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                Text('${v.wallet.name} · ${DateFormat('d MMM, HH.mm', 'id').format(t.date)}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          Text(rupiah(amount, sign: true),
              style: TextStyle(fontWeight: FontWeight.w900, color: isIn ? C.green : C.ink)),
        ],
      ),
    );
  }
}
