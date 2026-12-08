import 'package:flutter/material.dart';

/// Stylized 18-bar audio waveform matching Figma `02c · Chat — Vision & Voice`
/// (node `125:508`).
///
/// Highlights bars proportionally to [progress] (`0.0`–`1.0`) using
/// [playedColor] for elapsed bars and [unplayedColor] for remaining bars.
class VoiceWaveform extends StatelessWidget {
  const VoiceWaveform({
    super.key,
    required this.playedColor,
    required this.unplayedColor,
    this.progress = 0.0,
  });

  /// Exact 18-bar heights (px) from Figma `02c · Chat — Vision & Voice`.
  static const List<double> barHeights = <double>[
    8,
    14,
    20,
    11,
    24,
    16,
    9,
    18,
    26,
    13,
    7,
    19,
    22,
    10,
    15,
    21,
    12,
    8,
  ];

  final Color playedColor;
  final Color unplayedColor;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final playedCount =
        clamped > 0 ? (clamped * barHeights.length).ceil() : 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < barHeights.length; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Container(
            width: 3,
            height: barHeights[i],
            decoration: BoxDecoration(
              color: i < playedCount ? playedColor : unplayedColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ],
    );
  }
}
