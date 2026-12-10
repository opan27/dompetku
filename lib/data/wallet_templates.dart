// Template dompet siap pilih saat tambah dompet (PRD §6.8).
import 'database.dart';

/// Template dompet: nama awal (bisa diubah user), jenis, warna pastel token.
class WalletTemplate {
  const WalletTemplate({
    required this.name,
    required this.kind,
    required this.color,
  });
  final String name;
  final WalletKind kind;

  /// Warna hex `#RRGGBB` dari palet pastel (sama dengan token di core).
  final String color;
}

/// Template paylater: SPayLater, GoPayLater, Kredivo, Akulaku.
const paylaterTemplates = <WalletTemplate>[
  WalletTemplate(
      name: 'SPayLater', kind: WalletKind.paylater, color: '#FFDCC7'),
  WalletTemplate(
      name: 'GoPayLater', kind: WalletKind.paylater, color: '#C9F2D0'),
  WalletTemplate(name: 'Kredivo', kind: WalletKind.paylater, color: '#CFE6FF'),
  WalletTemplate(name: 'Akulaku', kind: WalletKind.paylater, color: '#FFD1E1'),
];
