import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../bills_controller.dart';

/// Baris "Pengingat tagihan" + sakelar. Menyalakan minta izin notifikasi;
/// ditolak → sakelar tetap mati + snackbar.
class ReminderToggleRow extends ConsumerWidget {
  const ReminderToggleRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(billReminderOnProvider);
    final busy = ref.watch(billReminderBusyProvider);

    Future<void> change(bool value) async {
      final message = await ref.read(billsControllerProvider).setReminder(value);
      if (message != null && context.mounted) showBrutalSnack(context, message);
    }

    return BrutalMenuRow(
      icon: BrutalIcons.bell,
      iconColor: AppColors.yellow,
      label: 'Pengingat tagihan',
      sub: 'H-3 & hari H, jam 09.00',
      trailing: BrutalToggle(
        value: on,
        semanticLabel: 'Pengingat tagihan',
        onChanged: busy ? null : change,
      ),
    );
  }
}
