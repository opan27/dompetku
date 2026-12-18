// Label tampilan Utang & piutang + pesan/tautan WA.
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/models.dart';
import 'package:dompetku/features/debts/debts_controller.dart';
import 'package:dompetku/services/whatsapp_launcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

DebtView _v({
  String person = 'Andi',
  DebtDirection dir = DebtDirection.theyOweMe,
  int amount = 200000,
  int paid = 0,
  String note = '',
  DateTime? due,
}) =>
    DebtView(Debt(id: 1, person: person, direction: dir, amount: amount, paid: paid, note: note, dueDate: due, createdAt: DateTime(2026)));

void main() {
  setUpAll(() => initializeDateFormatting('id'));
  final today = DateTime(2026, 12, 8);

  test('inisial', () {
    expect(debtInitials('Andi'), 'AN');
    expect(debtInitials('budi  santoso wijaya'), 'BS');
    expect(debtInitials(' '), '?');
  });

  test('warna avatar tetap & dari palet pastel', () {
    expect(debtAvatarColor('Andi'), debtAvatarColor('andi'));
    expect(AppPalette.pastel, contains(debtAvatarColor('Rina')));
  });

  test('chip jatuh tempo', () {
    expect(debtDueChip(_v(), today), isNull, reason: 'tanpa tanggal');
    expect(debtDueChip(_v(due: DateTime(2026, 12, 9), paid: 200000), today), isNull, reason: 'lunas');
    final soon = debtDueChip(_v(due: DateTime(2026, 12, 11)), today)!;
    expect((soon.label, soon.color), ('3 HARI LAGI', AppColors.peach));
    expect(debtDueChip(_v(due: DateTime(2026, 12, 9)), today)!.label, 'BESOK');
    expect(debtDueChip(_v(due: DateTime(2026, 12, 8)), today)!.label, 'HARI INI');
    final late = debtDueChip(_v(due: DateTime(2026, 12, 3)), today)!;
    expect((late.label, late.color), ('LEWAT 5 HARI', AppColors.pink));
    final far = debtDueChip(_v(due: DateTime(2026, 12, 20)), today)!;
    expect((far.label, far.color), ('20 DES', AppColors.surface));
    expect(debtDueChip(_v(due: DateTime(2027, 1, 20)), today)!.label, '20 JAN 2027');
  });

  test('baris cicilan', () {
    expect(debtPaidLine(_v(paid: 50000)), 'Udah bayar Rp 50.000 dari Rp 200.000');
    expect(debtPaidLine(_v(paid: 50000, dir: DebtDirection.iOwe)), 'Kamu udah bayar Rp 50.000 dari Rp 200.000');
  });

  test('pesan WA pakai sisa, catatan, jatuh tempo', () {
    expect(debtReminderText(_v(person: 'Budi', amount: 150000)),
        'Halo Budi! Cuma ngingetin soal utang Rp 150.000. Makasih ya!');
    expect(
      debtReminderText(_v(paid: 50000, note: 'Tiket konser', due: DateTime(2026, 12, 15))),
      'Halo Andi! Cuma ngingetin soal utang Rp 150.000 (Tiket konser, jatuh tempo 15 Des 2026). Makasih ya!',
    );
  });

  test('tautan wa.me ter-encode, nomor 0 → 62', () {
    expect(whatsAppUri('Halo Budi! Rp 1.000 & ok?').toString(),
        'https://wa.me/?text=Halo%20Budi!%20Rp%201.000%20%26%20ok%3F');
    expect(whatsAppUri('x', phone: '0812-3456').toString(), 'https://wa.me/628123456?text=x');
  });
}
