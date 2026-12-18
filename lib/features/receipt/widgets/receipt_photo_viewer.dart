import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Foto struk layar penuh di atas latar gelap; cubit/geser untuk zoom.
class ReceiptPhotoViewer extends StatelessWidget {
  const ReceiptPhotoViewer({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scrim,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(
                  child: Semantics(
                    image: true,
                    label: 'Foto struk',
                    child: Image.file(
                      File(path),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Padding(
                        padding: const EdgeInsets.all(AppSpace.huge),
                        child: Text(
                          'Fotonya udah nggak ada atau rusak.',
                          style: AppText.body.copyWith(color: AppColors.surface),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: AppSpace.big,
              left: AppSpace.screenH,
              child: BrutalIconButton(
                icon: const BrutalIcon(BrutalIcons.close),
                label: 'Tutup foto',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
