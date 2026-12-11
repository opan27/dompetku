import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../core/widgets/widgets.dart';
import '../capture/widgets/capture_prompt.dart';

/// Kerangka tab utama: isi tab (IndexedStack, state tiap tab terjaga) +
/// [BrutalBottomNav]. Tombol tengah + membuka layar Catat di atas shell.
/// Kartu "Catat transaksi ini?" (draft clipboard/share) dipasang di sini.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Tombol + menonjol di atas bar; body ikut di belakang nav,
      // padding bawah body otomatis ditambah tinggi nav (SafeArea di layar).
      extendBody: true,
      body: CapturePromptHost(child: shell),
      bottomNavigationBar: BrutalBottomNav(
        currentIndex: shell.currentIndex,
        // Tap tab aktif = balik ke halaman awal tab itu.
        onTap: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        onAdd: () => context.push(AppRoutes.add),
      ),
    );
  }
}
