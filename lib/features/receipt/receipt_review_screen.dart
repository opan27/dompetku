import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/database.dart' show Category, TxType;
import '../../data/providers.dart';
import '../../services/ocr/receipt_scanner.dart' show ReceiptPhotoStore, receiptPhotoStoreProvider;
import 'receipt_flow.dart';
import 'receipt_photo_exists.dart';
import 'receipt_review_controller.dart';
import 'widgets/review_info_sheet.dart';
import 'widgets/review_item_card.dart';
import 'widgets/review_sheets.dart';
import 'widgets/review_summary.dart';
import 'widgets/review_top.dart';

/// Review Struk (docs/design/13-review-struk.html): cek & koreksi hasil scan
/// sebelum dicatat. Keluar tanpa simpan → foto hasil scan dihapus.
class ReceiptReviewScreen extends ConsumerStatefulWidget {
  const ReceiptReviewScreen({super.key, required this.args});

  final ReviewArgs args;

  @override
  ConsumerState<ReceiptReviewScreen> createState() => _ReceiptReviewScreenState();
}

class _ReceiptReviewScreenState extends ConsumerState<ReceiptReviewScreen> {
  late final ReceiptPhotoStore _photos;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _photos = ref.read(receiptPhotoStoreProvider);
  }

  ReceiptReviewController get _c => ref.read(receiptReviewControllerProvider(widget.args).notifier);

  @override
  void dispose() {
    // Foto milik scan baru yang batal disimpan tidak boleh tertinggal.
    final scanned = widget.args.scanned;
    if (!_saved && scanned != null) _photos.delete(scanned.photoPath);
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final edit = widget.args.isEdit;
    // Ditandai sebelum menunggu: kalau layar dibuang selagi menyimpan, foto
    // yang sedang dipakai struk tidak ikut terhapus di dispose().
    _saved = true;
    final r = await _c.save();
    final id = r.id;
    if (id == null) _saved = false;
    if (!mounted) {
      // Gagal & layar sudah dibuang (dispose sudah lewat): buang fotonya di sini.
      final scanned = widget.args.scanned;
      if (!_saved && scanned != null) _photos.delete(scanned.photoPath);
      return;
    }
    if (r.error != null) {
      showBrutalSnack(context, r.error!);
      return;
    }
    if (id == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(edit ? 'Perubahan struk tersimpan!' : 'Struk tersimpan!',
            style: AppText.labelHeavy.copyWith(color: AppColors.surface)),
        behavior: SnackBarBehavior.floating,
        duration: AppDuration.snack,
      ));
    Navigator.of(context).pop(ReviewSaved(id));
  }

  /// Keluar lewat tombol kembali: diblokir selama menyimpan; ada perubahan
  /// → konfirmasi buang dulu.
  Future<void> _onPop(bool didPop) async {
    final s = ref.read(receiptReviewControllerProvider(widget.args)).valueOrNull;
    if (didPop || s == null || s.saving) return;
    final scan = !widget.args.isEdit;
    final ok = await showBrutalConfirm(
      context,
      title: scan ? 'Buang hasil scan?' : 'Buang perubahan?',
      message: scan
          ? 'Item & koreksi yang udah kamu atur bakal hilang, fotonya juga dibuang.'
          : 'Perubahan struk yang belum disimpan bakal hilang.',
      confirmLabel: 'Ya, buang',
      danger: true,
    );
    if (ok && mounted) Navigator.of(context).pop();
  }

  Future<void> _editInfo(ReviewState s) async {
    final info = await editReceiptInfo(context, s, ref.read(todayProvider));
    if (info != null) _c.setInfo(info);
  }

  Future<void> _pickCategory(int i, List<Category> cats, int? current) async {
    final id = await pickReceiptCategory(context, cats, current);
    if (id != null) _c.setCategory(i, id);
  }

  Future<void> _pickPerson(int i, String? current, List<String> draftNames) async {
    final known = ref.read(debtorNamesProvider).valueOrNull ?? const <String>[];
    final seen = <String>{};
    final names = [
      for (final n in [...draftNames, ...known])
        if (seen.add(n.toLowerCase())) n,
    ];
    final picked = await pickReceiptPerson(context, names, current);
    if (picked != null) _c.setPerson(i, picked);
  }

  Future<void> _pickWallet(List<WalletWithBalance> wallets, int current) async {
    final id = await pickReceiptWallet(context, wallets, current);
    if (id != null) _c.setWallet(id);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(receiptReviewControllerProvider(widget.args));
    ref.watch(debtorNamesProvider);
    final s = async.valueOrNull;
    return PopScope(
      canPop: !(s?.saving ?? false) && !(s?.dirty ?? false),
      onPopInvokedWithResult: (didPop, _) => _onPop(didPop),
      child: _content(async, s),
    );
  }

  Widget _content(AsyncValue<ReviewState> async, ReviewState? s) {
    final header = BrutalScreenHeader(
      title: 'Review struk',
      trailing: BrutalChip(label: widget.args.isEdit ? 'UBAH STRUK' : 'HASIL SCAN', color: AppColors.sky),
    );
    if (s == null || s.notFound) {
      final msg = s?.notFound == true
          ? 'Struknya udah nggak ada, mungkin barusan dihapus.'
          : (async.hasError ? 'Waduh, struknya gagal dibuka. Coba lagi ya.' : null);
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: AppSpace.screen,
            child: Column(children: [
              header,
              const SizedBox(height: AppSpace.huge),
              if (msg != null) Text(msg, style: AppText.bodyMed, textAlign: TextAlign.center),
            ]),
          ),
        ),
      );
    }

    final cats = ref.watch(categoriesByTypeProvider(TxType.expense)).valueOrNull ?? const <Category>[];
    final wallets = [
      for (final w in ref.watch(allWalletsProvider).valueOrNull ?? const <WalletWithBalance>[])
        if (!w.wallet.archived || w.id == s.draft.walletId) w,
    ];
    final wallet = wallets.where((w) => w.id == s.draft.walletId).firstOrNull;
    final hasPhoto = watchReceiptPhotoExists(ref, s.draft.photoPath);
    final fixedTop = MediaQuery.sizeOf(context).height >= AppSize.receiptFixedTopMinHeight;
    final items = s.draft.items;
    final draftNames = [for (final i in items) if (i.person != null) i.person!];

    final top = <Widget>[
      ReviewHeaderCard(
        state: s,
        onEdit: () => _editInfo(s),
        onPhoto: hasPhoto ? () => openReceiptPhoto(context, s.draft.photoPath!) : null,
      ),
      if (s.draft.receiptTotal != null) DiffBanner(state: s, onChoose: _c.choose),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Text('${items.length} item${s.isEdit ? '' : ' terbaca'}', style: AppText.titleSmall),
        ),
        if (items.isNotEmpty) ...[
          const SizedBox(width: AppSpace.md),
          const Flexible(child: Text('tap kategori untuk ganti', style: AppText.tileLabel, textAlign: TextAlign.end)),
        ],
      ]),
    ];
    final body = <Widget>[
      if (items.isEmpty)
        const Text(
          'Struknya belum kebaca jelas. Tambah item sendiri atau cuma catat totalnya aja ya.',
          style: AppText.bodyMed,
        ),
      for (var i = 0; i < items.length; i++)
        ReviewItemCard(
          key: ValueKey('review-item-${s.keys[i]}'),
          item: items[i],
          category: cats.where((c) => c.id == items[i].categoryId).firstOrNull,
          onToggle: () => _c.toggle(i),
          onName: (v) => _c.setName(i, v),
          onAmount: (v) => _c.setAmount(i, v),
          onCycleCategory: () => _c.cycleCategory(i, cats),
          onPickCategory: () => _pickCategory(i, cats, items[i].categoryId),
          onPickPerson: () => _pickPerson(i, items[i].person, draftNames),
        ),
      BrutalDashedButton(label: 'Tambah item', onPressed: _c.addItem),
      ReviewSummaryCard(state: s),
      BrutalMenuGroup(children: [
        BrutalMenuRow(
          icon: BrutalIcons.wallet,
          iconColor: AppColors.sky,
          label: 'Bayar pakai',
          sub: wallet?.wallet.name ?? 'Pilih dompet dulu',
          onTap: wallets.isEmpty ? null : () => _pickWallet(wallets, s.draft.walletId),
        ),
      ]),
      if (!s.isEdit)
        BrutalButton(
          label: 'Cuma catat total aja',
          variant: BrutalButtonVariant.white,
          size: BrutalButtonSize.small,
          onPressed: () => Navigator.of(context).pop(ReviewQuick(_c.quickResult())),
        ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.screenH, AppSpace.big, AppSpace.screenH, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              header,
              if (fixedTop) for (final w in top) ...[const SizedBox(height: AppSpace.xl), w],
            ]),
          ),
          Expanded(
            child: ListView(
              key: const Key('review-list'),
              padding: const EdgeInsets.fromLTRB(AppSpace.screenH, AppSpace.md, AppSpace.screenH, AppSpace.xl),
              children: [
                for (final w in [if (!fixedTop) ...top, ...body]) ...[w, const SizedBox(height: AppSpace.lg)],
              ],
            ),
          ),
          ReviewBottomBar(state: s, onSave: _save),
        ]),
      ),
    );
  }
}
