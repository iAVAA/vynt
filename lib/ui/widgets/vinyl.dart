import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/music_models.dart';
import '../../theme/tokens.dart';
import 'cover_art.dart';

/// A vinyl record with the cover printed on its label. Spins while [spinning].
class VinylRecord extends StatefulWidget {
  const VinylRecord({super.key, required this.size, this.labelUrl, this.spinning = false, this.seed = ''});

  final double size;
  final String? labelUrl;
  final bool spinning;
  final String seed;

  @override
  State<VinylRecord> createState() => _VinylRecordState();
}

class _VinylRecordState extends State<VinylRecord> with SingleTickerProviderStateMixin {
  // 33⅓ rpm is 1.8s per turn.
  late final AnimationController _spin =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant VinylRecord old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final shouldSpin = widget.spinning && !VyntMotion.reduced(context);
    if (shouldSpin && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!shouldSpin && _spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final label = s * 0.36;
    return RepaintBoundary(
      child: SizedBox(
        width: s,
        height: s,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Grooves never visibly rotate, so they're painted once.
            CustomPaint(size: Size.square(s), painter: _GroovePainter()),
            RotationTransition(
              turns: _spin,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CoverArt(url: widget.labelUrl, size: label, circle: true, seed: widget.seed),
                  // Spindle hole
                  Container(
                    width: s * 0.035,
                    height: s * 0.035,
                    decoration: const BoxDecoration(color: Color(0xFF0A0210), shape: BoxShape.circle),
                  ),
                ],
              ),
            ),
            // Fixed light reflection sells the rotation of the label.
            IgnorePointer(
              child: CustomPaint(size: Size.square(s), painter: _SheenPainter()),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroovePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF110716));
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = const Color(0xFF3A2245);
    for (double gr = r * 0.40; gr < r * 0.97; gr += r * 0.022) {
      canvas.drawCircle(c, gr, groove);
    }
    canvas.drawCircle(
      c,
      r * 0.985,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.02
        ..color = const Color(0xFF1B0D22),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SheenPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = SweepGradient(
        colors: [
          Colors.transparent,
          VyntColors.magenta.withValues(alpha: 0.16),
          Colors.transparent,
          Colors.transparent,
          VyntColors.violet.withValues(alpha: 0.14),
          Colors.transparent,
        ],
        stops: const [0.0, 0.12, 0.26, 0.5, 0.62, 0.76],
        transform: const GradientRotation(-math.pi / 5),
      ).createShader(rect);
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final path = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r * 0.98))
      ..addOval(Rect.fromCircle(center: c, radius: r * 0.37))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The record sleeve: square cover art with the disc sliding out of it.
/// [out] goes from 0 (tucked in) to 1 (half out) and is animated.
class VinylSleeve extends StatelessWidget {
  const VinylSleeve({
    super.key,
    required this.track,
    required this.size,
    this.playing = false,
    this.out = 0.28,
  });

  final Track track;
  final double size;
  final bool playing;
  final double out;

  @override
  Widget build(BuildContext context) {
    final slide = playing ? 0.5 : out;
    final dur = VyntMotion.of(context, VyntMotion.slow);
    final record = size * 0.94;
    return SizedBox(
      width: size * 1.5,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedPositioned(
            duration: dur,
            curve: VyntMotion.emphasized,
            left: size * 0.03 + size * slide,
            top: (size - record) / 2,
            child: VinylRecord(
              size: record,
              labelUrl: track.coverSmallUrl ?? track.coverUrl,
              spinning: playing,
              seed: track.title,
            ),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(VyntRadii.sm),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 24,
                  offset: const Offset(8, 12),
                ),
              ],
            ),
            child: CoverArt(url: track.coverUrl, size: size, radius: VyntRadii.sm, seed: track.title),
          ),
        ],
      ),
    );
  }
}

/// Three bars bouncing to show that something is playing.
class EqualizerBars extends StatefulWidget {
  const EqualizerBars({super.key, this.size = 14, this.color, this.active = true});
  final double size;
  final Color? color;
  final bool active;

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant EqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.active && !VyntMotion.reduced(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? VyntColors.magenta;
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _BarsPainter(_c.value, color, widget.active),
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.t, this.color, this.active);
  final double t;
  final Color color;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / 5;
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w;
    for (var i = 0; i < 3; i++) {
      final phase = (t * 2 * math.pi) + i * 2.1;
      final h = active ? (0.35 + 0.65 * (0.5 + 0.5 * math.sin(phase))) : 0.35;
      final x = w / 2 + i * w * 2;
      canvas.drawLine(Offset(x, size.height), Offset(x, size.height * (1 - h) + w / 2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => old.t != t || old.active != active;
}
