import 'package:flutter/material.dart';

import '../../core/widgets/widgets.dart';

/// Placeholder Backup & pulihkan — diganti layar asli di T-15.
class BackupScreen extends StatelessWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context) => const ComingSoonScreen(
        title: 'Backup & pulihkan',
        message: 'Simpan datamu ke file biar aman.',
      );
}
