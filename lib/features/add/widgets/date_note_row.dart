import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Satu baris ringkas: tombol tanggal (ikon kalender + "Hari ini"), tombol jam
/// ("HH.mm") dan ikon catatan yang membuka bottom sheet.
class DateNoteRow extends StatelessWidget {
  const DateNoteRow({
    super.key,
    required this.dateLabel,
    required this.onPickDate,
    required this.timeLabel,
    required this.onPickTime,
    required this.note,
    required this.onEditNote,
  });

  final String dateLabel;
  final VoidCallback onPickDate;

  /// Jam 24 jam, mis. "09.05".
  final String timeLabel;
  final VoidCallback onPickTime;

  /// Isi catatan saat ini ('' = belum ada).
  final String note;
  final VoidCallback onEditNote;

  @override
  Widget build(BuildContext context) {
    final hasNote = note.trim().isNotEmpty;
    final noteLabel = hasNote ? 'Catatan: $note' : 'Tambah catatan';
    return Row(
      children: [
        // Tanggal boleh menyusut (elipsis) di layar sempit / teks besar.
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: _pill(
                    onPressed: onPickDate,
                    semantic: 'Tanggal: $dateLabel. Ketuk buat ganti',
                    tooltip: 'Ganti tanggal',
                    child: _IconLabel(
                        icon: Icons.calendar_today_outlined, label: dateLabel, labelKey: const Key('add-date')),
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                _pill(
                  onPressed: onPickTime,
                  semantic: 'Jam: $timeLabel. Ketuk buat ganti',
                  tooltip: 'Ganti jam',
                  child: _IconLabel(icon: Icons.schedule, label: timeLabel, labelKey: const Key('add-time')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpace.md),
        // Ikon catatan: kuning muda kalau sudah ada isinya.
        BrutalIconButton(
          key: const Key('add-note'),
          icon: Icon(hasNote ? Icons.sticky_note_2 : Icons.sticky_note_2_outlined),
          label: noteLabel,
          color: hasNote ? AppColors.butter : AppColors.surface,
          radius: AppRadius.button,
          onPressed: onEditNote,
        ),
      ],
    );
  }

  Widget _pill({
    required VoidCallback onPressed,
    required String semantic,
    required String tooltip,
    required Widget child,
  }) =>
      BrutalPressable(
        onPressed: onPressed,
        height: AppSize.fieldCompact,
        radius: AppRadius.button,
        shadow: AppShadow.m,
        alignment: null,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        semanticLabel: semantic,
        tooltip: tooltip,
        child: child,
      );
}

class _IconLabel extends StatelessWidget {
  const _IconLabel({required this.icon, required this.label, this.labelKey});

  final IconData icon;
  final String label;
  final Key? labelKey;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppSize.icon, color: AppColors.ink),
          const SizedBox(width: AppSpace.sm),
          Flexible(
            child: Text(
              label,
              key: labelKey,
              style: AppText.labelHeavy,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
}
