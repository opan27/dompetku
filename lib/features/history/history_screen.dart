import 'package:flutter/material.dart';

import '../../core/widgets/widgets.dart';

/// Placeholder Riwayat — diganti layar asli di T-14.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) => const ComingSoonScreen(
        title: 'Riwayat',
        message: 'Semua catatanmu bakal bisa dicari di sini.',
      );
}
