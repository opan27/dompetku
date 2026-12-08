import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'gallery_section.dart';

/// Demo BrutalChip, BrutalTabs, BrutalToggle (semua state bisa dicoba).
class SelectionDemos extends StatefulWidget {
  const SelectionDemos({super.key});

  @override
  State<SelectionDemos> createState() => _SelectionDemosState();
}

class _SelectionDemosState extends State<SelectionDemos> {
  static const _filters = ['Semua', 'Keluar', 'Masuk', 'Auto'];

  String _filter = _filters.first;
  String _type = 'out';
  String _tab = 'budget';
  bool _bio = true;
  bool _reminder = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'BrutalChip',
          note: 'Badge statis & chip filter yang bisa dipilih.',
          children: [
            const GalleryLabel('Badge kecil'),
            const GalleryWrap(children: [
              BrutalChip(label: 'AMAN', color: AppColors.mint),
              BrutalChip(label: '82% · hati-hati', color: AppColors.peach),
              BrutalChip(label: 'JEBOL', color: AppColors.red),
              BrutalChip(label: 'Senin, 7 Des', color: AppColors.butter, shadow: AppShadow.s),
            ]),
            const GalleryLabel('Badge besar'),
            const GalleryWrap(children: [
              BrutalChip(label: 'LANGKAH 2/2', size: BrutalChipSize.large, color: AppColors.yellow),
              BrutalChip(
                label: 'ATUR DUIT TANPA PUSING',
                size: BrutalChipSize.large,
                shadow: AppShadow.m,
              ),
            ]),
            const GalleryLabel('Chip filter (terpilih = hitam teks kuning)'),
            GalleryWrap(children: [
              for (final f in _filters)
                BrutalChip(
                  label: f,
                  selected: f == _filter,
                  onTap: () => setState(() => _filter = f),
                ),
            ]),
          ],
        ),
        GallerySection(
          title: 'BrutalTabs',
          children: [
            const GalleryLabel('Tipe transaksi (warna per tipe)'),
            BrutalTabs<String>(
              items: const [
                BrutalTabItem(value: 'out', label: 'Keluar', activeColor: AppColors.peach),
                BrutalTabItem(value: 'in', label: 'Masuk', activeColor: AppColors.mint),
                BrutalTabItem(value: 'transfer', label: 'Transfer', activeColor: AppColors.sky),
              ],
              value: _type,
              onChanged: (v) => setState(() => _type = v),
            ),
            const GalleryLabel('Dua opsi (default kuning)'),
            BrutalTabs<String>(
              items: const [
                BrutalTabItem(value: 'budget', label: 'Budget'),
                BrutalTabItem(value: 'target', label: 'Target'),
              ],
              value: _tab,
              onChanged: (v) => setState(() => _tab = v),
            ),
          ],
        ),
        GallerySection(
          title: 'BrutalToggle',
          children: [
            _toggleRow('Buka pakai sidik jari', _bio, (v) => setState(() => _bio = v)),
            _toggleRow('Pengingat harian', _reminder, (v) => setState(() => _reminder = v)),
            _toggleRow('Nonaktif (nyala)', true, null),
            _toggleRow('Nonaktif (mati)', false, null),
          ],
        ),
      ],
    );
  }

  Widget _toggleRow(String label, bool value, ValueChanged<bool>? onChanged) {
    return Row(
      children: [
        Expanded(child: Text(label, style: AppText.body)),
        BrutalToggle(value: value, onChanged: onChanged, semanticLabel: label),
      ],
    );
  }
}
