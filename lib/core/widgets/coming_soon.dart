import 'package:flutter/material.dart';

import '../tokens.dart';
import 'dompi_mascot.dart';
import 'screen_header.dart';
import 'speech_bubble.dart';

/// Layar sementara untuk fitur yang belum jadi: header + Dompi melambai +
/// balon "Segera hadir". Diganti layar asli oleh task fiturnya.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title, this.message});

  final String title;

  /// Kalimat tambahan di balon, mis. "Grafik pengeluaranmu lagi disiapin."
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpace.screen,
          children: [
            BrutalScreenHeader(title: title),
            const SizedBox(height: AppSpace.huge * 2),
            const Center(child: DompiMascot(mood: DompiMood.wave, size: AppSize.dompiPin)),
            const SizedBox(height: AppSpace.section),
            Center(
              child: SpeechBubble(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Segera hadir', style: AppText.section),
                    if (message != null) ...[
                      const SizedBox(height: AppSpace.xs),
                      Text(message!, style: AppText.bubble, textAlign: TextAlign.center),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
