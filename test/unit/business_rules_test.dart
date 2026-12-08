// Test dasar aturan bisnis murni. Kasus batas PRD §5 (T-05) ada di test/unit/rules/.
import 'package:dompetku/data/business_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('status budget: <80% aman, 80–100% hati-hati, >100% jebol', () {
    expect(budgetStatusOf(spent: 79, limit: 100), BudgetStatus.aman);
    expect(budgetStatusOf(spent: 80, limit: 100), BudgetStatus.hatiHati);
    expect(budgetStatusOf(spent: 100, limit: 100), BudgetStatus.hatiHati);
    expect(budgetStatusOf(spent: 101, limit: 100), BudgetStatus.jebol);
  });

  test('sisa per hari termasuk hari ini, dibulatkan ke bawah, min 0', () {
    final month = DateTime(2026, 2);
    // 28 Feb 2026 = hari terakhir → sisa 1 hari.
    expect(
        dailyAllowance(
            limit: 1000, spent: 1, month: month, today: DateTime(2026, 2, 28)),
        999);
    expect(
        dailyAllowance(
            limit: 1000, spent: 0, month: month, today: DateTime(2026, 2, 1)),
        1000 ~/ 28);
    expect(
        dailyAllowance(
            limit: 100, spent: 200, month: month, today: DateTime(2026, 2, 1)),
        0);
    // Bulan yang sudah lewat → 0.
    expect(
        dailyAllowance(
            limit: 100, spent: 0, month: month, today: DateTime(2026, 3, 1)),
        0);
  });

  test('streak berakhir hari ini atau kemarin', () {
    final today = DateTime(2026, 3, 1);
    final dates = [DateTime(2026, 2, 28, 23), DateTime(2026, 2, 27)];
    expect(computeStreak(dates, today), 2); // lintas bulan, mulai kemarin
    expect(computeStreak(dates, DateTime(2026, 3, 2)), 0);
    expect(computeStreak([], today), 0);
  });

  test('monthKey & parseMonthKey', () {
    expect(monthKey(DateTime(2026, 3, 31)), '2026-03');
    expect(parseMonthKey('2026-12'), DateTime(2026, 12));
    expect(() => parseMonthKey('2026'), throwsFormatException);
  });
}
