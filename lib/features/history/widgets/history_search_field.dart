import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../history_controller.dart';

/// Kolom cari (catatan, kategori, dompet). Query dikirim ke controller setelah
/// jeda ketik [AppDuration.debounce]; tombol ✕ mengosongkan langsung.
class HistorySearchField extends ConsumerStatefulWidget {
  const HistorySearchField({super.key, required this.walletArg});

  final int? walletArg;

  @override
  ConsumerState<HistorySearchField> createState() => _HistorySearchFieldState();
}

class _HistorySearchFieldState extends ConsumerState<HistorySearchField> {
  final _text = TextEditingController();
  Timer? _debounce;

  HistoryController get _c => ref.read(historyControllerProvider(widget.walletArg).notifier);

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() {}); // tampil/sembunyikan tombol ✕
    _debounce?.cancel();
    _debounce = Timer(AppDuration.debounce, () => _c.setQuery(value));
  }

  void _clear() {
    _debounce?.cancel();
    _text.clear();
    setState(() {});
    _c.setQuery('');
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      textField: true,
      label: 'Cari transaksi',
      child: BrutalTextField(
        controller: _text,
        hint: 'Cari makan, gaji, GoPay…',
        height: AppSize.fieldSearch,
        textInputAction: TextInputAction.search,
        onChanged: _onChanged,
        onSubmitted: (v) {
          _debounce?.cancel();
          _c.setQuery(v);
        },
        prefix: const BrutalIcon(BrutalIcons.search),
        suffix: _text.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                constraints: const BoxConstraints.tightFor(width: AppSize.minTouch, height: AppSize.minTouch),
                padding: EdgeInsets.zero,
                onPressed: _clear,
                icon: const BrutalIcon(BrutalIcons.close, size: AppSize.iconChip),
              ),
      ),
    );
  }
}
