import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../services/notif/notif_models.dart' show InstalledApp;
import 'app_picker_screen.dart';
import 'auto_capture_controller.dart';
import 'widgets/capture_sections.dart';
import 'widgets/permission_card.dart';
import 'widgets/source_card.dart';

/// Catat otomatis dari notifikasi (PRD §6.11, §7.1, T-33; Android saja):
/// status izin akses notifikasi, sakelar utama, aplikasi yang dibaca
/// (petakan ke dompet), dan "Rekam notifikasi". Izin dicek ulang saat app
/// kembali dibuka. Logika di auto_capture_controller.dart.
class AutoCaptureScreen extends ConsumerStatefulWidget {
  const AutoCaptureScreen({super.key});

  @override
  ConsumerState<AutoCaptureScreen> createState() => _AutoCaptureScreenState();
}

class _AutoCaptureScreenState extends ConsumerState<AutoCaptureScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Balik dari Pengaturan sistem → cek ulang izin.
    if (state == AppLifecycleState.resumed) ref.invalidate(notifPermissionProvider);
  }

  Future<void> _pickApp() async {
    final app = await Navigator.of(context).push<InstalledApp>(
      MaterialPageRoute(builder: (_) => const AppPickerScreen()),
    );
    if (app == null || !mounted) return;
    // walletsProvider ditonton di build, jadi sudah termuat di sini.
    final wallets = ref.read(walletsProvider).valueOrNull ?? const <WalletWithBalance>[];
    final message = await ref.read(autoCaptureControllerProvider).addSource(app, wallets);
    if (mounted) showBrutalSnack(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final supported = ref.watch(autoCaptureSupportedProvider);
    final sources = ref.watch(notifSourcesProvider).valueOrNull;
    ref.watch(walletsProvider); // bahan tebak dompet saat pilih aplikasi
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpace.screen,
          children: [
            const BrutalScreenHeader(title: 'Catat otomatis'),
            const SizedBox(height: AppSpace.xxl),
            if (!supported)
              const _Unsupported()
            else ...[
              const PermissionCard(),
              const SizedBox(height: AppSpace.section),
              const BrutalMenuGroup(title: 'OTOMATIS', children: [AutoCaptureToggleRow()]),
              const SizedBox(height: AppSpace.huge),
              Semantics(header: true, child: const Text('Aplikasi yang dibaca', style: AppText.section)),
              const SizedBox(height: AppSpace.sm),
              const Text('Pilih aplikasi bank/e-wallet, lalu tentukan dompetnya.', style: AppText.hint),
              const SizedBox(height: AppSpace.xl),
              for (final s in sources ?? const <NotifSource>[]) ...[
                SourceCard(key: ValueKey('source-${s.packageName}'), source: s),
                const SizedBox(height: AppSpace.xxl),
              ],
              const SizedBox(height: AppSpace.xs),
              BrutalDashedButton(label: 'Pilih aplikasi', onPressed: _pickApp),
              const SizedBox(height: AppSpace.huge),
              const RecordSection(),
            ],
          ],
        ),
      ),
    );
  }
}

class _Unsupported extends StatelessWidget {
  const _Unsupported();

  @override
  Widget build(BuildContext context) => const BrutalBox(
        key: Key('auto-capture-unsupported'),
        color: AppColors.peach,
        shadow: AppShadow.l,
        child: Row(children: [
          DompiMascot(mood: DompiMood.happy, size: AppSize.dompiMini),
          SizedBox(width: AppSpace.xl),
          Expanded(
            child: Text('Fitur ini cuma ada di Android. Di HP ini, catat manual dulu ya!', style: AppText.body),
          ),
        ]),
      );
}
