import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../add_controller.dart' show addNoteMaxLength;

/// Tombol tanggal (ikon kalender + "Hari ini") + kolom catatan opsional.
class DateNoteRow extends StatefulWidget {
  const DateNoteRow({
    super.key,
    required this.dateLabel,
    required this.onPickDate,
    required this.initialNote,
    required this.onNoteChanged,
  });

  final String dateLabel;
  final VoidCallback onPickDate;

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
    return Row(
      children: [
        BrutalPressable(
          onPressed: widget.onPickDate,
          height: AppSize.fieldCompact,
          radius: AppRadius.button,
          shadow: AppShadow.m,
          alignment: null,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
          semanticLabel: 'Tanggal: ${widget.dateLabel}. Ketuk buat ganti',
          tooltip: 'Ganti tanggal',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.calendar_today_outlined, size: AppSize.icon, color: AppColors.ink),
              const SizedBox(width: AppSpace.sm),
              Text(widget.dateLabel, key: const Key('add-date'), style: AppText.labelHeavy),
            ],
          ),
        ),
        const SizedBox(width: AppSpace.xl),
        Expanded(
          child: BrutalTextField(
            controller: _note,
            hint: 'Catatan (opsional)',
            height: AppSize.fieldCompact,
            maxLength: addNoteMaxLength,
            textInputAction: TextInputAction.done,
            onChanged: widget.onNoteChanged,
          ),
        ),
      ],
    );
  }
}
