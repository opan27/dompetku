import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../add_controller.dart' show addNoteMaxLength;

/// Tombol tanggal (ikon kalender + "Hari ini"), tombol jam ("HH.mm") +
/// kolom catatan opsional.
class DateNoteRow extends StatefulWidget {
  const DateNoteRow({
    super.key,
    required this.dateLabel,
    required this.onPickDate,
    required this.timeLabel,
    required this.onPickTime,
    required this.initialNote,
    required this.onNoteChanged,
  });

  final String dateLabel;
  final VoidCallback onPickDate;

  /// Jam 24 jam, mis. "09.05".
  final String timeLabel;
  final VoidCallback onPickTime;

  /// Isi awal catatan (mode edit); perubahan berikutnya lewat [onNoteChanged].
  final String initialNote;
  final ValueChanged<String> onNoteChanged;

  @override
  State<DateNoteRow> createState() => _DateNoteRowState();
}

class _DateNoteRowState extends State<DateNoteRow> {
  late final _note = TextEditingController(text: widget.initialNote);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final date = BrutalPressable(
      onPressed: widget.onPickDate,
      height: AppSize.fieldCompact,
      radius: AppRadius.button,
      shadow: AppShadow.m,
      alignment: null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
      semanticLabel: 'Tanggal: ${widget.dateLabel}. Ketuk buat ganti',
      tooltip: 'Ganti tanggal',
      child: _IconLabel(
        icon: Icons.calendar_today_outlined,
        label: Text(widget.dateLabel, key: const Key('add-date'), style: AppText.labelHeavy),
      ),
    );
    final time = BrutalPressable(
      onPressed: widget.onPickTime,
      height: AppSize.fieldCompact,
      radius: AppRadius.button,
      shadow: AppShadow.m,
      alignment: null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      semanticLabel: 'Jam: ${widget.timeLabel}. Ketuk buat ganti',
      tooltip: 'Ganti jam',
      child: _IconLabel(
        icon: Icons.schedule,
        label: Text(widget.timeLabel, key: const Key('add-time'), style: AppText.labelHeavy),
      ),
    );
    final note = BrutalTextField(
      controller: _note,
      hint: 'Catatan (opsional)',
      height: AppSize.fieldCompact,
      maxLength: addNoteMaxLength,
      textInputAction: TextInputAction.done,
      onChanged: widget.onNoteChanged,
    );
    // Layar sempit: catatan turun ke baris sendiri supaya tidak kegencet.
    // (Pakai lebar layar, bukan LayoutBuilder: induknya mengukur intrinsik.)
    if (MediaQuery.sizeOf(context).width < AppSize.dateNoteInlineScreen) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(spacing: AppSpace.md, runSpacing: AppSpace.lg, children: [date, time]),
          const SizedBox(height: AppSpace.lg),
          note,
        ],
      );
    }
    return Row(
      children: [
        date,
        const SizedBox(width: AppSpace.md),
        time,
        const SizedBox(width: AppSpace.xl),
        Expanded(child: note),
      ],
    );
  }
}

class _IconLabel extends StatelessWidget {
  const _IconLabel({required this.icon, required this.label});

  final IconData icon;
  final Widget label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppSize.icon, color: AppColors.ink),
          const SizedBox(width: AppSpace.sm),
          label,
        ],
      );
}
