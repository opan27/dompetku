import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'gallery_section.dart';

/// Demo BrutalProgress (semua tone, strip, ukuran) dan BrutalTextField.
class ProgressInputDemos extends StatefulWidget {
  const ProgressInputDemos({super.key});

  @override
  State<ProgressInputDemos> createState() => _ProgressInputDemosState();
}

class _ProgressInputDemosState extends State<ProgressInputDemos> {
  double _value = 0.6;
  bool _hidden = true;

  // Tone mengikuti aturan status budget: < 80% aman, < 100% hati-hati, sisanya jebol.
  BrutalProgressTone get _tone => _value >= 1
      ? BrutalProgressTone.danger
      : _value >= 0.8
          ? BrutalProgressTone.warning
          : BrutalProgressTone.safe;

  void _step(double d) => setState(() => _value = (_value + d).clamp(0.0, 1.2));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'BrutalProgress',
          note: 'Lebar beranimasi 400 ms tiap nilai berubah.',
          children: [
            GalleryLabel('Interaktif: ${(_value * 100).round()}% · ${_tone.name}'),
            BrutalProgress(value: _value, tone: _tone, striped: true, semanticLabel: 'Progress contoh'),
            Row(children: [
              Expanded(
                child: BrutalButton(
                  label: '− 10%',
                  variant: BrutalButtonVariant.white,
                  size: BrutalButtonSize.small,
                  onPressed: _value <= 0 ? null : () => _step(-0.1),
                ),
              ),
              const SizedBox(width: AppSpace.xl),
              Expanded(
                child: BrutalButton(
                  label: '+ 10%',
                  variant: BrutalButtonVariant.yellow,
                  size: BrutalButtonSize.small,
                  onPressed: _value >= 1.2 ? null : () => _step(0.1),
                ),
              ),
            ]),
            const GalleryLabel('Tone polos: aman · hati-hati · jebol'),
            const BrutalProgress(value: 0.45),
            const BrutalProgress(value: 0.82, tone: BrutalProgressTone.warning),
            const BrutalProgress(value: 1.1, tone: BrutalProgressTone.danger),
            const GalleryLabel('Bergaris'),
            const BrutalProgress(value: 0.64, striped: true, height: AppSize.progressLarge),
            const BrutalProgress(value: 0.82, tone: BrutalProgressTone.warning, striped: true),
            const GalleryLabel('Warna kustom & kecil'),
            const BrutalProgress(value: 0.5, color: AppColors.chartPurple, height: AppSize.progressSmall),
            const BrutalProgress(value: 0.3, color: AppColors.chartBlue, height: AppSize.progressSmall),
            const BrutalProgress(value: 0),
          ],
        ),
        GallerySection(
          title: 'BrutalTextField',
          children: [
            const BrutalTextField(label: 'Nama panggilan', hint: 'Mis. Ipin'),
            BrutalTextField(
              label: 'Kata sandi cadangan',
              hint: 'Minimal 6 huruf',
              obscureText: _hidden,
              suffix: BrutalIconButton(
                icon: const BrutalIcon(BrutalIcons.eye),
                label: _hidden ? 'Lihat sandi' : 'Sembunyikan sandi',
                shadow: AppShadow.none,
                border: AppStroke.thin,
                onPressed: () => setState(() => _hidden = !_hidden),
              ),
            ),
            const BrutalTextField(
              hint: 'Cari transaksi…',
              height: AppSize.fieldSearch,
              prefix: Icon(Icons.search),
            ),
            const BrutalTextField(label: 'Nonaktif', hint: 'Nggak bisa diisi', enabled: false),
          ],
        ),
      ],
    );
  }
}
