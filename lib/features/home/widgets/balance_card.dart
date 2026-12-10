import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../home_controller.dart';
import 'paylater_lines.dart';

/// Kartu saldo kuning: total saldo non-paylater (count-up), tombol mata,
/// label periode budget berjalan, chip masuk/keluar periode ini, baris
/// paylater (kalau berutang), dan Dompi mengintip di pojok kanan bawah.
class BalanceCard extends ConsumerWidget {
  const BalanceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(homeHiddenProvider);
    final total = ref.watch(totalBalanceProvider).valueOrNull;
    final summary = ref.watch(currentPeriodSummaryProvider).valueOrNull;
    final period = ref.watch(homePeriodLabelProvider);
    final mood = ref.watch(homeDompiMoodProvider);
    String money(int v) => hidden ? hiddenRupiah : rupiah(v);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        BrutalBox(
          color: AppColors.yellow,
          radius: AppRadius.hero,
          border: AppStroke.thick,
          shadow: AppShadow.xl,
          padding: const EdgeInsets.all(AppSpace.big),
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                // Dibacakan bersama nominal (CountUpRupiah.semanticPrefix).
                const ExcludeSemantics(child: Text('Total saldo', style: AppText.labelLarge)),
                _EyeButton(
                  hidden: hidden,
                  onTap: () => ref.read(homeControllerProvider).setHideBalance(!hidden),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.only(right: AppSize.dompiCardInset),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: total == null
                      ? const Text(hiddenRupiah, style: AppText.amountL)
                      : CountUpRupiah(value: total, hidden: hidden, semanticPrefix: 'Total saldo'),
                ),
              ),
              if (period != null) ...[
                const SizedBox(height: AppSpace.xxs),
                Padding(
                  padding: const EdgeInsets.only(right: AppSize.dompiCardInset),
                  child: Text(period, key: const Key('home-period'), style: AppText.tileLabel),
                ),
              ],
              const SizedBox(height: AppSpace.xl),
              Padding(
                padding: const EdgeInsets.only(right: AppSize.dompiCardInset),
                child: Wrap(
                  spacing: AppSpace.md,
                  runSpacing: AppSpace.md,
                  children: [
                    _SummaryChip(
                      text: '▲ ${money(summary?.income ?? 0)} masuk',
                      spoken: 'Masuk periode ini ${hidden ? 'disembunyikan' : rupiah(summary?.income ?? 0)}',
                      color: AppColors.mint,
                    ),
                    _SummaryChip(
                      text: '▼ ${money(summary?.expense ?? 0)} keluar',
                      spoken: 'Keluar periode ini ${hidden ? 'disembunyikan' : rupiah(summary?.expense ?? 0)}',
                      color: AppColors.surface,
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: AppSize.dompiCardInset),
                child: PaylaterLines(),
              ),
            ],
          ),
        ),
        Positioned(
          right: AppSize.dompiPeekRight,
          bottom: AppSize.dompiPeekBottom,
          child: DompiMascot(mood: mood, size: AppSize.dompiCard),
        ),
      ],
    );
  }
}

/// Tombol mata tanpa bingkai (ikon 18), area sentuh 44.
class _EyeButton extends StatelessWidget {
  const _EyeButton({required this.hidden, required this.onTap});

  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = hidden ? 'Tampilkan saldo' : 'Sembunyikan saldo';
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        button: true,
        toggled: hidden,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onTap,
          child: SizedBox.square(
            dimension: AppSize.minTouch,
            child: Center(
              child: BrutalIcon(hidden ? BrutalIcons.eyeOff : BrutalIcons.eye, size: AppSize.eyeIcon),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.text, required this.spoken, required this.color});

  final String text;
  final String spoken;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: BrutalChip(
        label: text,
        color: color,
        size: BrutalChipSize.small,
      ),
    );
  }
}
