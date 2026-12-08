import 'package:flutter/material.dart';

import '../../../core/theme.dart';

/// Satu seksi di galeri: judul komponen + isi demo.
class GallerySection extends StatelessWidget {
  const GallerySection({super.key, required this.title, required this.children, this.note});

  final String title;
  final String? note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.huge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: AppText.section)),
          if (note != null) ...[
            const SizedBox(height: AppSpace.xs),
            Text(note!, style: AppText.caption),
          ],
          const SizedBox(height: AppSpace.xl),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.xl),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Label kecil di atas satu varian.
class GalleryLabel extends StatelessWidget {
  const GalleryLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: AppText.label);
}

/// Baris varian yang otomatis turun baris kalau tidak muat.
class GalleryWrap extends StatelessWidget {
  const GalleryWrap({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.xl,
      runSpacing: AppSpace.xl,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }
}

/// Umpan balik singkat saat komponen ditekan.
void galleryToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, style: AppText.body.copyWith(color: AppColors.yellow)),
      backgroundColor: AppColors.ink,
      duration: const Duration(seconds: 1),
      behavior: SnackBarBehavior.floating,
    ));
}
