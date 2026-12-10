import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import 'widgets/account_groups.dart';
import 'widgets/profile_card.dart';

/// Akun & pengaturan (PRD §6.11, docs/design/12-akun.html): kartu profil,
/// grup Kelola, Otomatis (catat otomatis, pengingat tagihan, periode budget),
/// Keamanan & tampilan, dan Data.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          key: const Key('account-list'),
          padding: AppSpace.screen,
          children: const [
            BrutalScreenHeader(title: 'Akun', showBack: false),
            SizedBox(height: AppSpace.section),
            ProfileCard(),
            SizedBox(height: AppSpace.section),
            AutomationGroup(),
            SizedBox(height: AppSpace.section),
            SecurityGroup(),
            SizedBox(height: AppSpace.section),
            DataGroup(),
            SizedBox(height: AppSpace.section),
            ManageGroup(),
          ],
        ),
      ),
    );
  }
}
