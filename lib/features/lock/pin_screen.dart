import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/theme.dart';

const _storage = FlutterSecureStorage();
const _pinKey = 'pin_hash';
const _bioKey = 'bio_enabled';

String _hash(String pin) => sha256.convert(utf8.encode('dompetku:$pin')).toString();

/// Layar PIN: buat PIN baru kalau belum ada, kalau sudah ada minta PIN / sidik jari.
class PinScreen extends StatefulWidget {
  const PinScreen({super.key});

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  final _auth = LocalAuthentication();
  String _pin = '';
  String? _savedHash;
  bool _loading = true;
  String? _error;

  bool get _isCreate => _savedHash == null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _savedHash = await _storage.read(key: _pinKey);
    setState(() => _loading = false);
    if (!_isCreate && await _storage.read(key: _bioKey) == '1') _tryBiometric();
  }

  Future<void> _tryBiometric() async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'Buka Dompetku',
        options: const AuthenticationOptions(biometricOnly: true),
      );
      if (ok && mounted) context.go('/home');
    } catch (_) {/* fallback ke PIN */}
  }

  Future<void> _press(String k) async {
    if (k == 'del') {
      if (_pin.isNotEmpty) setState(() => _pin = _pin.substring(0, _pin.length - 1));
      return;
    }
    if (_pin.length >= 6) return;
    setState(() {
      _pin += k;
      _error = null;
    });
    if (_pin.length < 6) return;

    if (_isCreate) {
      await _storage.write(key: _pinKey, value: _hash(_pin));
      final canBio = await _auth.canCheckBiometrics;
      if (canBio) await _storage.write(key: _bioKey, value: '1');
      if (mounted) context.go('/home');
    } else if (_hash(_pin) == _savedHash) {
      if (mounted) context.go('/home');
    } else {
      setState(() {
        _pin = '';
        _error = 'PIN salah, coba lagi';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: SizedBox());
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              Text(
                _isCreate ? 'Bikin PIN dulu, yuk' : 'Masukkan PIN',
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                _error ?? (_isCreate ? '6 angka biar cuma kamu yang bisa buka.' : 'Halo lagi!'),
                style: TextStyle(fontWeight: FontWeight.w600, color: _error != null ? C.red : C.ink),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(6, (i) {
                  final filled = i < _pin.length;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: BrutalBox(
                      color: filled ? C.yellow : Colors.white,
                      radius: 12,
                      border: 2.5,
                      shadow: filled ? 3 : 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: filled ? C.ink : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const Spacer(),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.8,
                physics: const NeverScrollableScrollPhysics(),
                children: ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'bio', '0', 'del'].map((k) {
                  if (k == 'bio') {
                    return _isCreate
                        ? const SizedBox()
                        : BrutalButton(
                            color: C.mint,
                            shadow: 3,
                            onTap: _tryBiometric,
                            child: const Icon(Icons.fingerprint, color: C.ink),
                          );
                  }
                  return BrutalButton(
                    color: k == 'del' ? C.peach : Colors.white,
                    shadow: 3,
                    onTap: () => _press(k),
                    child: k == 'del'
                        ? const Icon(Icons.backspace_outlined, color: C.ink)
                        : Text(k, style: const TextStyle(fontSize: 22)),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
