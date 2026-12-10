import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../budget_controller.dart';

/// Dompi 96 (bob; panik = bob cepat) + balon di kanannya, sejajar bawah.
class DompiTalkRow extends StatelessWidget {
  const DompiTalkRow({super.key, required this.talk});

  final DompiTalk talk;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        DompiMascot(mood: talk.mood, size: AppSize.dompiAlert),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Padding(
            // Balon sedikit naik, ekornya menunjuk ke Dompi (desain: 24).
            padding: const EdgeInsets.only(bottom: AppSpace.huge),
            // Tanpa liveRegion: balon ikut berubah tiap data masuk, jangan
            // diumumkan berulang ke pembaca layar.
            child: SpeechBubble(key: const Key('budget-bubble'), text: talk.text, color: talk.color),
          ),
        ),
      ],
    );
  }
}
