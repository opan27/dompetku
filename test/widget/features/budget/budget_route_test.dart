// Tab Budget/Target lewat URL: `/budget?tab=target`, tombol cepat "Target"
// di Beranda, dan tab terakhir tetap terbuka saat kembali lewat nav bawah.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/features/budget/budget_controller.dart';
import 'package:dompetku/features/budget/widgets/budget_tab.dart';
import 'package:dompetku/features/budget/widgets/target_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

BudgetTab _activeTab(WidgetTester tester) =>
    tester.widget<BrutalTabs<BudgetTab>>(find.byType(BrutalTabs<BudgetTab>)).value;

Finder _navItem(String label) => find.descendant(of: find.byType(BrutalBottomNav), matching: find.text(label));

void main() {
  test('budgetTabFromUri', () {
    expect(budgetTabFromUri(Uri.parse(budgetTabLocation(BudgetTab.target))), BudgetTab.target);
    expect(budgetTabFromUri(Uri.parse('/budget?tab=budget')), BudgetTab.budget);
    expect(budgetTabFromUri(Uri.parse('/budget')), isNull);
    expect(budgetTabFromUri(Uri.parse('/budget?tab=ngawur')), isNull);
    expect(budgetTabFromUri(Uri.parse('/home?tab=target')), isNull);
  });

  testWidgets('/budget membuka tab Budget, /budget?tab=target tab Target', (tester) async {
    await pumpRouterApp(tester, initialLocation: AppRoutes.budget);
    expect(_activeTab(tester), BudgetTab.budget);
    expect(find.byType(BudgetTabView), findsOneWidget);
  });

  testWidgets('/budget?tab=target langsung di tab Target', (tester) async {
    await pumpRouterApp(tester, initialLocation: budgetTabLocation(BudgetTab.target));
    expect(_activeTab(tester), BudgetTab.target);
    expect(find.byType(TargetTabView), findsOneWidget);
  });

  testWidgets('tombol cepat Target di Beranda membuka tab Target', (tester) async {
    await pumpRouterApp(tester, initialLocation: AppRoutes.home);
    final quick = find.descendant(of: find.byType(Scrollable).first, matching: find.text('Target'));
    await tester.tap(quick.first);
    await tester.pumpAndSettle();
    expect(_activeTab(tester), BudgetTab.target);
    expect(find.byType(TargetTabView), findsOneWidget);
  });

  testWidgets('tab terakhir tetap terbuka setelah pindah tab nav', (tester) async {
    await pumpRouterApp(tester, initialLocation: budgetTabLocation(BudgetTab.target));
    await tester.tap(find.descendant(of: find.byType(BrutalTabs<BudgetTab>), matching: find.text('Budget')));
    await tester.pumpAndSettle();
    expect(_activeTab(tester), BudgetTab.budget);
    await tester.tap(_navItem('Beranda'));
    await tester.pumpAndSettle();
    await tester.tap(_navItem('Target'));
    await tester.pumpAndSettle();
    expect(_activeTab(tester), BudgetTab.budget);
  });
}
