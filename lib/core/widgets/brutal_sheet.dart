import 'package:flutter/material.dart';

import '../tokens.dart';

/// Bingkai bottom sheet bergaya kartun: latar bg, garis tebal di atas & samping,
/// sudut atas 24, judul 18/900. Isi bisa digulir dan ikut naik saat keyboard muncul.
class BrutalSheet extends StatelessWidget {
  const BrutalSheet({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.vertical(top: Radius.circular(AppRadius.sheet));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.bg,
          borderRadius: radius,
          border: Border(
            top: BorderSide(color: AppColors.ink, width: AppStroke.thick),
            left: BorderSide(color: AppColors.ink, width: AppStroke.thick),
            right: BorderSide(color: AppColors.ink, width: AppStroke.thick),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: AppSpace.screen,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(header: true, child: Text(title, style: AppText.section)),
                const SizedBox(height: AppSpace.section),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Buka [BrutalSheet] (atau widget lain) sebagai modal bottom sheet.
///
/// [useRootNavigator] `true` untuk layar di dalam shell (tab bawah): sheet
/// tampil di atas nav bawah, jadi tombolnya tidak ketutup nav.
Future<T?> showBrutalSheet<T>(BuildContext context, WidgetBuilder builder, {bool useRootNavigator = false}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: useRootNavigator,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: AppColors.ink.withValues(alpha: 0.4),
      builder: builder,
    );

/// Info singkat di bawah layar (mis. "Dompet BCA diarsipkan").
void showBrutalSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, style: AppText.label.copyWith(color: AppColors.yellow)),
      backgroundColor: AppColors.ink,
      behavior: SnackBarBehavior.floating,
      duration: AppDuration.snack,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile)),
    ));
}
