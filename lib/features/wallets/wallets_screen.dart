import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import 'widgets/archived_section.dart';
import 'widgets/wallet_flows.dart';
import 'widgets/wallet_list.dart';
import 'widgets/wallets_header.dart';

/// Dompet (PRD §6.8, docs/design/08-dompet.html): total saldo di header,
/// kartu dompet aktif (tap → aksi Top up / Transfer / Riwayat), tambah dompet,
/// dan bagian "Diarsipkan". Logika di wallets_controller.dart.
///
/// Aksi kartu mendorong URL (kontrak query, lihat wallets_controller.dart):
/// `/add?type=income&wallet=<id>`, `/add?type=transfer&from=<id>`,
/// `/history?wallet=<id>`.
class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpace.screen,
          children: [
            const WalletsHeader(),
            const SizedBox(height: AppSpace.section),
            const WalletList(),
            const SizedBox(height: AppSpace.section),
            BrutalDashedButton(label: 'Tambah dompet', onPressed: () => openWalletForm(context)),
            const ArchivedSection(),
          ],
        ),
      ),
    );
  }
}
