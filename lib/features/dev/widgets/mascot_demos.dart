import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'gallery_section.dart';

/// Demo DompiMascot: semua mood + interaktif (ganti mood → pop, sakelar animasi).
class MascotDemos extends StatefulWidget {
  const MascotDemos({super.key});

  @override
  State<MascotDemos> createState() => _MascotDemosState();
}

class _MascotDemosState extends State<MascotDemos> {
  DompiMood _mood = DompiMood.happy;
  bool _animate = true;

  void _nextMood() =>
      setState(() => _mood = DompiMood.values[(_mood.index + 1) % DompiMood.values.length]);

  @override
  Widget build(BuildContext context) {
    return GallerySection(
      title: 'DompiMascot',
      note: 'Bob 3 dtk (panik 1,2 dtk), pop 500 ms. Mati kalau "kurangi gerak" aktif.',
      children: [
        GalleryWrap(children: [
          for (final m in DompiMood.values)
            Column(mainAxisSize: MainAxisSize.min, children: [
              DompiMascot(mood: m, size: AppSize.dompiSmall, animate: _animate),
              const SizedBox(height: AppSpace.xs),
              GalleryLabel(m.name),
            ]),
        ]),
        GalleryLabel('Interaktif: ${_mood.name}'),
        Center(child: DompiMascot(mood: _mood, size: AppSize.dompiPin, animate: _animate)),
        Row(children: [
          Expanded(
            child: BrutalButton(
              label: 'Ganti mood',
              variant: BrutalButtonVariant.yellow,
              size: BrutalButtonSize.small,
              onPressed: _nextMood,
            ),
          ),
          const SizedBox(width: AppSpace.xl),
          const Text('Animasi', style: AppText.label),
          const SizedBox(width: AppSpace.md),
          BrutalToggle(
            value: _animate,
            semanticLabel: 'Animasi Dompi',
            onChanged: (v) => setState(() => _animate = v),
          ),
        ]),
      ],
    );
  }
}
