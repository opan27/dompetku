import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import 'export_controller.dart';
import 'widgets/export_summary.dart';

/// Export Excel/PDF/CSV (PRD §6.11 & §7, T-35): pilih rentang tanggal,
/// format, lihat jumlah transaksi, lalu "Export & bagikan" (share sheet).
/// Tombol aksi selalu terlihat di bawah. Logika di export_controller.dart.
class ExportScreen extends ConsumerWidget {
  const ExportScreen({super.key});

  Future<void> _pickRange(BuildContext context, WidgetRef ref) async {
    final s = ref.read(exportControllerProvider);
    final today = ref.read(todayProvider);
    final last = DateTime(today.year, 12, 31);
    final picked = await showDateRangePicker(
      context: context,
      locale: const Locale('id'),
      firstDate: DateTime(2000),
      lastDate: last,
      initialDateRange: DateTimeRange(start: s.from, end: s.to.isAfter(last) ? last : s.to),
      helpText: 'Pilih rentang tanggal',
      cancelText: 'Batal',
      confirmText: 'Pilih',
      saveText: 'Pilih',
    );
    if (picked != null) ref.read(exportControllerProvider.notifier).setRange(picked.start, picked.end);
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final busy = ref.read(exportBusyProvider.notifier);
    busy.state = true;
    final message = await ref.read(exportControllerProvider.notifier).export();
    if (busy.mounted) busy.state = false;
    if (message != null && context.mounted) showBrutalSnack(context, message);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(exportControllerProvider);
    final c = ref.read(exportControllerProvider.notifier);
    final count = ref.watch(exportCountProvider).valueOrNull;
    final busy = ref.watch(exportBusyProvider);
    final canExport = !busy && (count ?? 0) > 0;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: AppSpace.screen,
                children: [
                  const BrutalScreenHeader(title: 'Export data'),
                  const SizedBox(height: AppSpace.huge),
                  const Text('Rentang tanggal', style: AppText.label),
                  const SizedBox(height: AppSpace.md),
                  Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
                    BrutalChip(
                      label: 'Bulan ini',
                      selected: s.preset == ExportPreset.thisMonth,
                      onTap: () => c.setPreset(ExportPreset.thisMonth),
                    ),
                    BrutalChip(
                      label: 'Bulan lalu',
                      selected: s.preset == ExportPreset.lastMonth,
                      onTap: () => c.setPreset(ExportPreset.lastMonth),
                    ),
                    BrutalChip(
                      label: 'Pilih tanggal',
                      selected: s.preset == ExportPreset.custom,
                      onTap: () => _pickRange(context, ref),
                    ),
                  ]),
                  const SizedBox(height: AppSpace.section),
                  ExportSummary(selection: s, count: count),
                  const SizedBox(height: AppSpace.huge),
                  const Text('Format file', style: AppText.label),
                  const SizedBox(height: AppSpace.md),
                  BrutalTabs<ExportFormat>(
                    items: const [
                      BrutalTabItem(value: ExportFormat.csv, label: 'CSV'),
                      BrutalTabItem(value: ExportFormat.excel, label: 'Excel'),
                      BrutalTabItem(value: ExportFormat.pdf, label: 'PDF'),
                    ],
                    value: s.format,
                    onChanged: c.setFormat,
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text(exportFormatHint(s.format), style: AppText.caption),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.screenH, AppSpace.md, AppSpace.screenH, AppSpace.huge),
              child: BrutalButton(
                key: const Key('export-button'),
                label: busy ? 'Lagi dibikin…' : 'Export & bagikan',
                onPressed: canExport ? () => _export(context, ref) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keterangan singkat tiap format.
String exportFormatHint(ExportFormat f) => switch (f) {
      ExportFormat.csv => 'Ringan, bisa dibuka di Excel / Google Sheets.',
      ExportFormat.excel => 'File .xlsx: sheet Transaksi + Ringkasan per kategori.',
      ExportFormat.pdf => 'Laporan rapi siap dicetak atau dikirim.',
    };
