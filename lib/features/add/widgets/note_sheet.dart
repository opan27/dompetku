import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../add_controller.dart' show addNoteMaxLength;

/// Buka bottom sheet catatan. Hasil: teks baru, atau `null` kalau ditutup
/// tanpa disimpan.
Future<String?> showNoteSheet(BuildContext context, String initial) =>
    showBrutalSheet<String>(context, (_) => NoteSheet(initial: initial));

/// Isi bottom sheet catatan: kolom teks (maks [addNoteMaxLength]) + tombol simpan.
class NoteSheet extends StatefulWidget {
  const NoteSheet({super.key, required this.initial});

  final String initial;

  @override
  State<NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<NoteSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() => Navigator.of(context).pop(_text.text);

  @override
  Widget build(BuildContext context) {
    return BrutalSheet(
      title: 'Catatan',
      children: [
        BrutalTextField(
          controller: _text,
          hint: 'Mis. makan siang bareng tim',
          maxLength: addNoteMaxLength,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _done(),
        ),
        const SizedBox(height: AppSpace.section),
        BrutalButton(label: 'Simpan catatan', onPressed: _done),
      ],
    );
  }
}
