import 'package:flutter/material.dart';

import '../../../core/widgets/widgets.dart';

/// Dialog pilih tanggal jatuh tempo bulanan 1–31. null = batal.
Future<int?> showBillDayPicker(BuildContext context, int current) => showBrutalDayPicker(
      context,
      current: current,
      title: 'Tanggal jatuh tempo',
      hint: 'Bulan yang lebih pendek otomatis pakai tanggal terakhirnya.',
    );
