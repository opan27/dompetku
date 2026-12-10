import 'package:flutter/material.dart';

import '../../../core/theme.dart';

/// Penanda singkat selama data tab dimuat.
class TabLoading extends StatelessWidget {
  const TabLoading({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpace.huge),
        child: Center(child: Text('Bentar, Dompi lagi ngitung...', style: AppText.caption)),
      );
}

/// Pesan ramah kalau data tab gagal dimuat.
class TabError extends StatelessWidget {
  const TabError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.huge),
        child: Text(message, style: AppText.bodyMed, textAlign: TextAlign.center),
      );
}
