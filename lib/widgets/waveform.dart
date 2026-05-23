import 'package:flutter/material.dart';

/// Oscilloscope-style amplitude line used on the Diagnose screen, both live
/// (while recording) and frozen (review / result). Each sample is a 0..1
/// loudness value; consecutive samples alternate above/below the centre line
/// to produce the familiar zig-zag waveform look.
class WaveformView extends StatelessWidget {
  const WaveformView({
    super.key,
    required this.samples,
    this.slots,
    this.height = 180,
    this.strokeWidth = 2.6,
  });

  /// Loudness values in chronological order, each in the 0..1 range.
  final List<double> samples;

  /// Total horizontal slots to spread [samples] across. When set (live
  /// recording) the line grows from the left edge as samples arrive; when
  /// null the samples fill the full width (frozen waveform).
  final int? slots;

  final double height;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _WaveformPainter(
          samples: samples,
          slots: slots,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.samples,
    required this.slots,
    required this.strokeWidth,
  });

  final List<double> samples;
  final int? slots;
  final double strokeWidth;

  // Recorded portion fades from bright teal into a muted grey tail, matching
  // the "already captured → still to come" look in the design.
  static const List<Color> _colors = [
    Color(0xFF6FC3D2),
    Color(0xFF1597A8),
    Color(0xFF09637E),
    Color(0xFFB7C4C8),
  ];
  static const List<double> _stops = [0.0, 0.35, 0.7, 1.0];

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty) return;

    final double mid = size.height / 2;
    final double maxAmp = (size.height / 2) * 0.9;
    final int count = (slots == null || slots! <= 0) ? samples.length : slots!;
    final double dx = count <= 1 ? 0 : size.width / (count - 1);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(colors: _colors, stops: _stops)
          .createShader(Offset.zero & size);

    final path = Path();
    for (int i = 0; i < samples.length; i++) {
      final double amp = samples[i].clamp(0.0, 1.0);
      final int sign = i.isEven ? -1 : 1;
      final double x = dx * i;
      final double y = mid + sign * amp * maxAmp;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter old) => true;
}
