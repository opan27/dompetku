import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../services/ocr/receipt_scanner.dart';
import '../add_controller.dart';

/// Pesan kalau total struk tidak terbaca.
const scanNoTotalMessage = 'Totalnya nggak kebaca, ketik manual ya.';

/// Pesan kalau scan gagal karena error (kamera/ML Kit).
const scanErrorMessage = 'Waduh, struknya gagal dibaca. Coba lagi ya.';

/// Pilih sumber foto (Kamera / Galeri) di bottom sheet kecil; null = batal.
Future<ImageSource?> pickScanSource(BuildContext context) => showBrutalSheet<ImageSource>(
      context,
      (context) => BrutalSheet(
        title: 'Scan struk dari mana?',
        children: [
          BrutalMenuGroup(children: [
            BrutalMenuRow(
              icon: BrutalIcons.camera,
              iconColor: AppColors.sky,
              label: 'Kamera',
              sub: 'Foto struknya sekarang',
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            BrutalMenuRow(
              icon: BrutalIcons.image,
              iconColor: AppColors.lilac,
              label: 'Galeri',
              sub: 'Pilih foto struk yang udah ada',
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ]),
        ],
      ),
    );

/// Alur scan struk di Catat: pilih sumber → scan → isi nominal & catatan
/// (sumber transaksi `ocr`). Batal memilih/memotret = diam saja.
Future<void> scanReceiptFlow(BuildContext context, WidgetRef ref, AddArgs args) async {
  final scanner = ref.read(receiptScannerProvider);
  final source = await pickScanSource(context);
  if (source == null || !context.mounted) return;
  final ReceiptScanResult? result;
  try {
    result = await scanner.scan(source);
  } catch (_) {
    if (context.mounted) showBrutalSnack(context, scanErrorMessage);
    return;
  }
  if (result == null || !context.mounted) return;
  final ok = ref.read(addControllerProvider(args).notifier).applyScan(result);
  // Berhasil: nominal yang terisi sudah jadi tanda (tanpa snackbar yang
  // menutupi tombol Simpan).
  if (!ok) showBrutalSnack(context, scanNoTotalMessage);
}

/// Jalankan [scanReceiptFlow] sekali setelah form tampil (tombol cepat
/// "Scan struk" di Beranda → `/add?scan=1`).
class AutoScan extends ConsumerStatefulWidget {
  const AutoScan({super.key, required this.args, required this.enabled, required this.child});

  final AddArgs args;
  final bool enabled;
  final Widget child;

  @override
  ConsumerState<AutoScan> createState() => _AutoScanState();
}

class _AutoScanState extends ConsumerState<AutoScan> {
  @override
  void initState() {
    super.initState();
    if (widget.enabled && ref.read(receiptScannerProvider).isSupported) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) scanReceiptFlow(context, ref, widget.args);
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Tombol "Tempel dari notifikasi": isi form dari teks clipboard; tidak
/// terbaca → snackbar santai. Berhasil: nominal yang terisi jadi tanda.
Future<void> pasteCaptureFlow(BuildContext context, WidgetRef ref, AddArgs args) async {
  final ok = await ref.read(addControllerProvider(args).notifier).pasteFromClipboard();
  if (!ok && context.mounted) showBrutalSnack(context, pasteNotFoundMessage);
}
