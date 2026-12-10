import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import 'intro_controller.dart';
import 'widgets/nickname_parts.dart';

/// Langkah nama panggilan setelah Intro (PRD §6.12, gaya docs/design/05-masuk.html
/// tab Daftar). "Lanjut" simpan nama → Buat PIN; "Nanti aja" lewati.
/// Tombol tetap di atas keyboard; isi tengah bisa digulir.
class NicknameScreen extends ConsumerStatefulWidget {
  const NicknameScreen({super.key});

  @override
  ConsumerState<NicknameScreen> createState() => _NicknameScreenState();
}

class _NicknameScreenState extends ConsumerState<NicknameScreen> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Isi ulang nama yang pernah disimpan (intro diulang sebelum PIN dibuat).
    ref.listenManual(nicknameControllerProvider, (prev, next) {
      final saved = next.saved;
      if (prev?.loading != false && !next.loading && saved != null && _text.text.isEmpty) {
        _text.value = TextEditingValue(text: saved, selection: TextSelection.collapsed(offset: saved.length));
      }
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  NicknameController get _controller => ref.read(nicknameControllerProvider.notifier);

  void _go(String? target) {
    if (target == null || !mounted) return;
    FocusScope.of(context).unfocus();
    context.go(target);
  }

  Future<void> _submit() async => _go(await _controller.submit(_text.text));

  void _back() => context.canPop() ? context.pop() : context.go(AppRoutes.intro);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(nicknameControllerProvider);
    // Keyboard muncul → Dompi disembunyikan supaya kolom & tombol tetap muat.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    const h = AppSpace.screenH;
    return Scaffold(
      body: SafeArea(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: AppSize.introTextScaleMax,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(h, AppSpace.screen.top, h, 0),
                child: NicknameHeader(onBack: _back),
              ),
              Expanded(
                // Selebar layar supaya bayangan kolom tidak terpotong tepi gulir.
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(h, AppSpace.xxl, h, AppSpace.xxl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!keyboard) ...[
                        const NicknameGreeting(),
                        const SizedBox(height: AppSpace.xxl),
                      ],
                      BrutalTextField(
                        label: 'Nama panggilan',
                        hint: 'Ipin',
                        controller: _text,
                        enabled: !state.loading,
                        maxLength: AppSize.nicknameMaxLength,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [LengthLimitingTextInputFormatter(AppSize.nicknameMaxLength)],
                        onChanged: (_) => _controller.edited(),
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: AppSpace.md),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          state.error ?? 'Cuma disimpan di HP ini, nggak dikirim ke mana-mana.',
                          style:
                              state.error == null ? AppText.caption : AppText.hint.copyWith(color: AppColors.redText),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(h, 0, h, AppSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BrutalButton(label: 'Lanjut', onPressed: state.saving || state.loading ? null : _submit),
                    const SizedBox(height: AppSpace.md),
                    Center(child: BrutalLink(label: 'Nanti aja', onTap: () => _go(_controller.skip()))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
