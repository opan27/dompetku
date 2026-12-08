import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'gallery_section.dart';

/// Demo Keypad mode nominal & PIN (dengan/tanpa sidik jari).
class KeypadDemo extends StatefulWidget {
  const KeypadDemo({super.key});

  @override
  State<KeypadDemo> createState() => _KeypadDemoState();
}

class _KeypadDemoState extends State<KeypadDemo> {
  static const _pinLength = 6;

  KeypadMode _mode = KeypadMode.amount;
  bool _bio = true;
  int _amount = 0;
  String _pin = '';

  void _onDigits(String d) => setState(() {
        if (_mode == KeypadMode.amount) {
          _amount = applyAmountDigits(_amount, d);
        } else if (_pin.length < _pinLength) {
          _pin += d;
        }
      });

  void _onBackspace() => setState(() {
        if (_mode == KeypadMode.amount) {
          _amount = removeAmountDigit(_amount);
        } else if (_pin.isNotEmpty) {
          _pin = _pin.substring(0, _pin.length - 1);
        }
      });

  @override
  Widget build(BuildContext context) {
    final isPin = _mode == KeypadMode.pin;
    return GallerySection(
      title: 'Keypad',
      note: 'Nominal: 1–9, 000, 0, hapus. PIN: slot kiri bawah kosong / sidik jari.',
      children: [
        BrutalTabs<KeypadMode>(
          items: const [
            BrutalTabItem(value: KeypadMode.amount, label: 'Nominal'),
            BrutalTabItem(value: KeypadMode.pin, label: 'PIN'),
          ],
          value: _mode,
          onChanged: (m) => setState(() => _mode = m),
        ),
        if (isPin)
          Row(
            children: [
              const Expanded(child: Text('Tombol sidik jari', style: AppText.body)),
              BrutalToggle(
                value: _bio,
                semanticLabel: 'Tampilkan tombol sidik jari',
                onChanged: (v) => setState(() => _bio = v),
              ),
            ],
          ),
        BrutalBox(
          shadow: AppShadow.lPlus,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isPin ? 'PIN' : 'Nominal', style: AppText.label),
              const SizedBox(height: AppSpace.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  isPin ? _pinMask : rupiah(_amount),
                  style: AppText.amountXL,
                ),
              ),
            ],
          ),
        ),
        Keypad(
          mode: _mode,
          onDigits: _onDigits,
          onBackspace: _onBackspace,
          onBiometric: isPin && _bio ? () => galleryToast(context, 'Sidik jari dicoba') : null,
        ),
      ],
    );
  }

  // Titik terisi untuk digit yang sudah diketik, garis untuk sisanya.
  String get _pinMask => List.generate(_pinLength, (i) => i < _pin.length ? '●' : '–').join(' ');
}
