import 'dart:math' as math;

import 'package:flutter/material.dart';

class DhofarPaymentLoadingDialog extends StatefulWidget {
  const DhofarPaymentLoadingDialog({super.key});

  @override
  State<DhofarPaymentLoadingDialog> createState() =>
      _DhofarPaymentLoadingDialogState();
}

class _DhofarPaymentLoadingDialogState extends State<DhofarPaymentLoadingDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const accentGreen = Color(0xFF1EF17F);
    const accentGold = Color(0xFFC6A04E);
    const panel = Color(0xFF202126);

    return Material(
      color: Colors.transparent,
      child: Container(
        width: 310,
        padding: const EdgeInsets.all(1.4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.24),
              accentGreen.withValues(alpha: 0.72),
              accentGold.withValues(alpha: 0.66),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.46),
              blurRadius: 34,
              offset: const Offset(0, 18),
            ),
            BoxShadow(
              color: accentGreen.withValues(alpha: 0.16),
              blurRadius: 44,
              spreadRadius: 4,
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(26, 28, 26, 24),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 106,
                height: 106,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (context, child) {
                        return Transform.rotate(
                          angle: _controller.value * math.pi * 2,
                          child: child,
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: SweepGradient(
                            colors: [
                              accentGreen.withValues(alpha: 0),
                              accentGreen,
                              accentGold,
                              accentGreen.withValues(alpha: 0),
                            ],
                            stops: const [0.0, 0.28, 0.66, 1.0],
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF292B31),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.credit_card_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 106,
                      height: 106,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Loading to payment',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'جاري التحويل إلى الدفع',
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                height: 4,
                width: 142,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(
                    colors: [accentGreen, accentGold],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DhofarDonationResultDialog extends StatefulWidget {
  final bool success;
  final double omrAmount;
  final String? errorMessage;
  final VoidCallback? onClose;

  const DhofarDonationResultDialog({
    super.key,
    required this.success,
    required this.omrAmount,
    this.errorMessage,
    this.onClose,
  });

  @override
  State<DhofarDonationResultDialog> createState() =>
      _DhofarDonationResultDialogState();
}

class _DhofarDonationResultDialogState extends State<DhofarDonationResultDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF1EF17F);
    const gold = Color(0xFFC6A04E);
    const red = Color(0xFFFF6B6B);
    const panel = Color(0xFF1E1F23);

    final isSuccess = widget.success;
    final accent = isSuccess ? green : red;
    final icon = isSuccess
        ? Icons.volunteer_activism_rounded
        : Icons.info_rounded;
    final title = isSuccess ? 'Sadaqah received' : 'Payment not completed';
    final arabicTitle = isSuccess ? 'تم استلام صدقتك' : 'لم تكتمل عملية الدفع';
    final message = isSuccess
        ? 'May it be accepted and multiplied in goodness.'
        : 'No donation was recorded. Please try again when ready.';
    final arabicMessage = isSuccess
        ? 'نسأل الله أن يتقبلها ويضاعف أجرها'
        : 'لم يتم تسجيل أي تبرع. يرجى المحاولة مرة أخرى.';
    final closeText = isSuccess ? 'Done / تم' : 'Close / إغلاق';
    final details = widget.errorMessage?.trim();

    return Material(
      color: Colors.transparent,
      child: Container(
        width: 330,
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.all(1.4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.20),
              accent.withValues(alpha: 0.72),
              gold.withValues(alpha: isSuccess ? 0.76 : 0.36),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.52),
              blurRadius: 38,
              offset: const Offset(0, 20),
            ),
            BoxShadow(
              color: accent.withValues(alpha: 0.16),
              blurRadius: 42,
              spreadRadius: 3,
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(28),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      final glow = 0.16 + (_controller.value * 0.10);
                      final scale = 0.96 + (_controller.value * 0.04);

                      return Transform.scale(
                        scale: scale,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                accent.withValues(alpha: 0.32),
                                accent.withValues(alpha: glow),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.56, 1.0],
                            ),
                          ),
                          child: child,
                        ),
                      );
                    },
                    child: Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isSuccess
                                ? const [green, gold]
                                : const [red, Color(0xFF9A2F43)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.28),
                              blurRadius: 22,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Icon(icon, color: Colors.white, size: 36),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  arabicTitle,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                if (isSuccess) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: Colors.white.withValues(alpha: 0.08),
                      border: Border.all(color: green.withValues(alpha: 0.38)),
                    ),
                    child: Text(
                      'OMR ${widget.omrAmount.toStringAsFixed(3)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.86),
                    fontSize: 16,
                    height: 1.32,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  arabicMessage,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 15,
                    height: 1.32,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (!isSuccess && details != null && details.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Text(
                      details,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 13,
                        height: 1.32,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isSuccess ? green : Colors.white,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: widget.onClose,
                    child: Text(
                      closeText,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DhofarDialWithSparkles extends StatelessWidget {
  final double diameter;
  final String valueText;
  final String subtitle;
  final bool dragging;
  final bool sliderActive;
  final double progress;
  final double pulse;
  final bool showTapHint;
  final VoidCallback onTap;
  final VoidCallback onDragStart;
  final void Function(double dy) onDragUpdate;
  final VoidCallback onDragEnd;

  const DhofarDialWithSparkles({
    super.key,
    required this.diameter,
    required this.valueText,
    required this.subtitle,
    required this.dragging,
    required this.sliderActive,
    required this.progress,
    required this.pulse,
    required this.showTapHint,
    required this.onTap,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  @override
  Widget build(BuildContext context) {
    final scale = 0.96 + pulse * 0.04;
    final bool anyInteraction = sliderActive || dragging;

    final CustomPainter sparklePainter = anyInteraction
        ? _DhofarOldSparklePainter(progress: progress, active: true)
        : _DhofarNewSparklePainter(progress: progress, active: false);

    return GestureDetector(
      onTap: onTap,
      onVerticalDragStart: (_) => onDragStart(),
      onVerticalDragUpdate: (d) => onDragUpdate(d.delta.dy),
      onVerticalDragEnd: (_) => onDragEnd(),
      child: Transform.scale(
        scale: scale,
        child: SizedBox(
          width: diameter,
          height: diameter,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(size: Size.square(diameter), painter: sparklePainter),
              Container(
                width: diameter - 6,
                height: diameter - 6,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color.fromARGB(51, 255, 248, 248),
                      blurRadius: 28,
                      spreadRadius: 1,
                      offset: Offset(0, 14),
                    ),
                    BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 56,
                      spreadRadius: 6,
                      offset: Offset(0, 20),
                    ),
                  ],
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 255, 255, 255),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 16,
                        spreadRadius: -4,
                        offset: const Offset(0, 6),
                      ),
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.4),
                        blurRadius: 22,
                        spreadRadius: 10,
                      ),
                    ],
                    border: Border.all(
                      color: const Color.fromARGB(
                        255,
                        129,
                        201,
                        133,
                      ).withValues(alpha: 0.9),
                      width: 8,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        valueText,
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(
                              color: Colors.black87,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                              fontSize: diameter * 0.23,
                            ),
                      ),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.black.withValues(alpha: .75),
                              fontWeight: FontWeight.w700,
                              fontSize: diameter * 0.085,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: diameter * (0.04 + pulse * 0.01),
                left: 0,
                right: 0,
                child: Icon(
                  Icons.keyboard_arrow_up_rounded,
                  size: diameter * 0.17,
                  color: Colors.black87,
                ),
              ),
              Positioned(
                bottom: diameter * (0.04 + pulse * 0.01),
                left: 0,
                right: 0,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: diameter * 0.17,
                  color: Colors.black87,
                ),
              ),
              if (showTapHint)
                Positioned(
                  bottom: diameter * 0.16,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: DhofarTapGestureHint(progress: pulse),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

const String dhofarSlideGestureHintSemanticsLabel =
    'Slide up to choose donation amount';
const String dhofarTapGestureHintSemanticsLabel =
    'Tap donation amount gesture hint';

double _dhofarUnitInterval(double value) => value.clamp(0.0, 1.0).toDouble();

double _dhofarFadeInOut(
  double value, {
  double fadeInEnd = 0.18,
  double fadeOutStart = 0.72,
}) {
  final v = _dhofarUnitInterval(value);
  if (v < fadeInEnd) {
    return Curves.easeOutCubic.transform(_dhofarUnitInterval(v / fadeInEnd));
  }
  if (v > fadeOutStart) {
    return Curves.easeInCubic.transform(
      _dhofarUnitInterval((1 - v) / (1 - fadeOutStart)),
    );
  }
  return 1;
}

double _dhofarSlideGestureWaveOpacity(double progress) {
  final t = _dhofarUnitInterval(progress);
  if (t < 0.08) {
    return Curves.easeOutCubic.transform(t / 0.08) * 0.88;
  }
  if (t < 0.68) return 1;
  if (t >= 0.88) return 0;

  return Curves.easeInCubic.transform((0.88 - t) / 0.20);
}

class DhofarTapGestureHint extends StatelessWidget {
  final double progress;
  final double size;

  const DhofarTapGestureHint({
    super.key,
    required this.progress,
    this.size = 92,
  });

  @override
  Widget build(BuildContext context) {
    final t = _dhofarUnitInterval(progress);
    final firstPulse = Curves.easeOutCubic.transform(t);
    final secondPulse = Curves.easeOutCubic.transform((t + 0.48) % 1.0);
    final press = math.sin(t * math.pi);
    const green = Color(0xFF1EF17F);
    const gold = Color(0xFFC6A04E);

    return Semantics(
      label: dhofarTapGestureHintSemanticsLabel,
      container: true,
      child: ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              _DhofarGesturePulseRing(
                size: size * 0.82,
                scale: 0.78 + firstPulse * 0.42,
                opacity: (1 - firstPulse) * 0.62,
                color: green,
                width: 2.8,
              ),
              _DhofarGesturePulseRing(
                size: size * 0.7,
                scale: 0.82 + secondPulse * 0.46,
                opacity: (1 - secondPulse) * 0.34,
                color: gold,
                width: 2.2,
              ),
              Transform.scale(
                scale: 0.96 + press * 0.05,
                child: Container(
                  width: size * 0.64,
                  height: size * 0.64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.34),
                        Colors.black.withValues(alpha: 0.64),
                      ],
                      stops: const [0.0, 1.0],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.34),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: green.withValues(alpha: 0.28),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 14,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: size * 0.08,
                right: size * 0.12,
                child: DhofarTapGestureClickFeedback(
                  progress: t,
                  size: size * 0.44,
                  color: gold,
                ),
              ),
              _DhofarGestureHandMark(
                progress: t,
                size: size * 0.56,
                tilt: -0.08,
                glowColor: green,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DhofarSlideGestureHint extends StatelessWidget {
  final double progress;
  final double size;

  const DhofarSlideGestureHint({
    super.key,
    required this.progress,
    this.size = 76,
  });

  @override
  Widget build(BuildContext context) {
    final t = _dhofarUnitInterval(progress);
    final lift = Curves.easeInOutCubic.transform(t);
    final press = math.sin(t * math.pi);
    final waveOpacity = _dhofarSlideGestureWaveOpacity(t);
    const green = Color(0xFF1EF17F);
    const gold = Color(0xFFC6A04E);

    return Semantics(
      label: dhofarSlideGestureHintSemanticsLabel,
      container: true,
      child: ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size * 1.2,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              DhofarSlideGestureMotionWave(progress: t, size: size),
              Positioned(
                top: size * 0.1,
                left: size * 0.45,
                child: Opacity(
                  opacity: waveOpacity * 0.72,
                  child: Container(
                    width: size * 0.13,
                    height: size * 0.62,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          green.withValues(alpha: 0.0),
                          green.withValues(alpha: 0.42),
                          gold.withValues(alpha: 0.58),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: green.withValues(alpha: 0.16),
                          blurRadius: 14,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _DhofarGestureTrailDrop(
                top: size * (0.13 - lift * 0.04),
                left: size * 0.4,
                size: size * 0.16,
                opacity: waveOpacity * (0.52 + press * 0.18),
                color: gold,
              ),
              _DhofarGestureTrailDrop(
                top: size * (0.28 - lift * 0.06),
                left: size * 0.58,
                size: size * 0.12,
                opacity: waveOpacity * (0.48 + (1 - press) * 0.14),
                color: green,
              ),
              _DhofarGestureTrailDrop(
                top: size * (0.43 - lift * 0.08),
                left: size * 0.35,
                size: size * 0.1,
                opacity: waveOpacity * 0.42,
                color: Colors.white,
              ),
              Align(
                alignment: const Alignment(0, 0.12),
                child: Transform.translate(
                  offset: Offset(0, -press * 5),
                  child: Transform.scale(
                    scale: 1 + press * 0.04,
                    child: _DhofarGestureHandMark(
                      progress: t,
                      size: size * 0.74,
                      tilt: -0.24,
                      glowColor: green,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: size * 0.22,
                right: size * 0.17,
                child: _DhofarGesturePulseRing(
                  size: size * 0.36,
                  scale: 0.78 + press * 0.28,
                  opacity: 0.25 + press * 0.32,
                  color: gold,
                  width: 1.8,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DhofarSlideGestureMotionWave extends StatelessWidget {
  final double progress;
  final double size;

  const DhofarSlideGestureMotionWave({
    super.key,
    required this.progress,
    this.size = 76,
  });

  @override
  Widget build(BuildContext context) {
    final opacity = _dhofarSlideGestureWaveOpacity(progress);

    return Opacity(
      opacity: opacity,
      child: CustomPaint(
        size: Size(size * 0.86, size * 1.12),
        painter: _DhofarSlideGestureMotionWavePainter(
          progress: _dhofarUnitInterval(progress),
          intensity: opacity,
        ),
      ),
    );
  }
}

class DhofarTapGestureClickFeedback extends StatelessWidget {
  final double progress;
  final double size;
  final Color color;

  const DhofarTapGestureClickFeedback({
    super.key,
    required this.progress,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final t = _dhofarUnitInterval(progress);
    final press = Curves.easeOutBack.transform(math.sin(t * math.pi).abs());
    final ripple = Curves.easeOutCubic.transform(t);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _DhofarGesturePulseRing(
            size: size * 0.86,
            scale: 0.76 + ripple * 0.34,
            opacity: (1 - ripple) * 0.5,
            color: color,
            width: 1.6,
          ),
          Transform.translate(
            offset: Offset(0, press * 2.8),
            child: Transform.scale(
              scaleX: 1.04,
              scaleY: 1 - press * 0.12,
              child: Container(
                width: size * 0.46,
                height: size * 0.24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(size * 0.09),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.95),
                      color.withValues(alpha: 0.88),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 7,
                      offset: Offset(0, 2 + press * 2),
                    ),
                    BoxShadow(
                      color: color.withValues(alpha: 0.38),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: size * 0.12,
            right: size * 0.16,
            child: Container(
              width: size * 0.16,
              height: size * 0.16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFF5B1).withValues(alpha: 0.95),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.58),
                    blurRadius: 9,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DhofarSlideGestureMotionWavePainter extends CustomPainter {
  final double progress;
  final double intensity;

  const _DhofarSlideGestureMotionWavePainter({
    required this.progress,
    required this.intensity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (intensity <= 0.01) return;

    const green = Color(0xFF1EF17F);
    const gold = Color(0xFFC6A04E);
    const cyan = Color(0xFF78E7FF);
    final base = Offset(size.width * 0.5, size.height * 0.86);
    final lift = Curves.easeInOutCubic.transform(progress);
    final travel = size.height * (0.62 * lift);

    for (int i = 0; i < 4; i++) {
      final phase = _dhofarUnitInterval(progress - i * 0.08);
      final localOpacity =
          _dhofarFadeInOut(phase, fadeInEnd: 0.08, fadeOutStart: 0.64) *
          intensity;
      if (localOpacity <= 0.01) continue;

      final vertical = travel * (0.52 + i * 0.12);
      final sway = math.sin((phase + i * 0.2) * math.pi * 2) * size.width * 0.1;
      final end = Offset(
        size.width * (0.5 + (i - 1.5) * 0.08),
        base.dy - vertical,
      );
      final control = Offset(
        size.width * (0.18 + i * 0.18) + sway,
        base.dy - vertical * 0.55,
      );

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4.2 - i * 0.55
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            green.withValues(alpha: localOpacity * 0.0),
            cyan.withValues(alpha: localOpacity * 0.58),
            gold.withValues(alpha: localOpacity * 0.82),
          ],
        ).createShader(Offset.zero & size);

      final path = Path()
        ..moveTo(base.dx + (i - 1) * size.width * 0.05, base.dy)
        ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
      canvas.drawPath(path, paint);

      final dropPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = Colors.white.withValues(alpha: localOpacity * 0.74);
      canvas.drawCircle(end, 2.6 + i * 0.25, dropPaint);
    }

    for (int ring = 0; ring < 3; ring++) {
      final ringProgress = _dhofarUnitInterval(progress * 1.12 - ring * 0.12);
      final ringOpacity =
          _dhofarFadeInOut(ringProgress, fadeInEnd: 0.05, fadeOutStart: 0.55) *
          intensity;
      if (ringOpacity <= 0.01) continue;

      final radius = size.width * (0.16 + ringProgress * 0.32);
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 - ring * 0.35
        ..color = cyan.withValues(alpha: ringOpacity * 0.42);

      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(base.dx, base.dy - travel * 0.2),
          width: radius * 1.42,
          height: radius * 0.72,
        ),
        ringPaint,
      );
    }
  }

  @override
  bool shouldRepaint(
    covariant _DhofarSlideGestureMotionWavePainter oldDelegate,
  ) => oldDelegate.progress != progress || oldDelegate.intensity != intensity;
}

class _DhofarGesturePulseRing extends StatelessWidget {
  final double size;
  final double scale;
  final double opacity;
  final Color color;
  final double width;

  const _DhofarGesturePulseRing({
    required this.size,
    required this.scale,
    required this.opacity,
    required this.color,
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: _dhofarUnitInterval(opacity),
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: color.withValues(alpha: 0.64),
              width: width,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.18),
                blurRadius: 16,
                spreadRadius: 1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DhofarGestureTrailDrop extends StatelessWidget {
  final double top;
  final double left;
  final double size;
  final double opacity;
  final Color color;

  const _DhofarGestureTrailDrop({
    required this.top,
    required this.left,
    required this.size,
    required this.opacity,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      left: left,
      child: Opacity(
        opacity: _dhofarUnitInterval(opacity),
        child: Transform.rotate(
          angle: -0.72,
          child: Container(
            width: size * 0.72,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(size),
                topRight: Radius.circular(size),
                bottomLeft: Radius.circular(size),
                bottomRight: Radius.circular(size * 0.26),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.86),
                  color.withValues(alpha: 0.78),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.18),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DhofarGestureHandMark extends StatelessWidget {
  final double progress;
  final double size;
  final double tilt;
  final Color glowColor;

  const _DhofarGestureHandMark({
    required this.progress,
    required this.size,
    required this.tilt,
    required this.glowColor,
  });

  @override
  Widget build(BuildContext context) {
    final wobble = math.sin(progress * math.pi * 2) * 0.035;
    final iconSize = size * 0.76;

    return Transform.rotate(
      angle: tilt + wobble,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size * 0.96,
              height: size * 0.96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    glowColor.withValues(alpha: 0.28),
                    glowColor.withValues(alpha: 0.0),
                  ],
                  stops: const [0.0, 1.0],
                ),
              ),
            ),
            Align(
              alignment: const Alignment(0, 0.72),
              child: Container(
                width: size * 0.48,
                height: size * 0.13,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.26),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            for (final offset in const [
              Offset(1.8, 2.0),
              Offset(-1.2, 1.1),
              Offset(1.2, -0.8),
            ])
              Transform.translate(
                offset: offset,
                child: Icon(
                  Icons.touch_app_rounded,
                  size: iconSize + 3,
                  color: Colors.black.withValues(alpha: 0.88),
                ),
              ),
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFE7FFF0)],
              ).createShader(bounds),
              child: Icon(
                Icons.touch_app_rounded,
                size: iconSize,
                color: Colors.white,
              ),
            ),
            Positioned(
              top: size * 0.18,
              right: size * 0.23,
              child: Container(
                width: size * 0.09,
                height: size * 0.09,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFFF5B1).withValues(alpha: 0.92),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFC6A04E).withValues(alpha: 0.52),
                      blurRadius: 9,
                    ),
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

class DhofarAmountSlider extends StatefulWidget {
  final int minIndex;
  final int maxIndex;
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final VoidCallback onSlideStart;
  final VoidCallback onSlideEnd;
  final bool showHint;

  const DhofarAmountSlider({
    super.key,
    required this.minIndex,
    required this.maxIndex,
    required this.currentIndex,
    required this.onIndexChanged,
    required this.onSlideStart,
    required this.onSlideEnd,
    required this.showHint,
  });

  @override
  State<DhofarAmountSlider> createState() => _DhofarAmountSliderState();
}

class _DhofarAmountSliderState extends State<DhofarAmountSlider>
    with SingleTickerProviderStateMixin {
  static const double _thumbSize = 60.0;
  static const double _padding = 16.0;

  late final AnimationController _hintCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();

  bool _isDragging = false;

  @override
  void dispose() {
    _hintCtrl.dispose();
    super.dispose();
  }

  void _updateFromLocalOffset(Offset localPosition, double height) {
    final totalSteps = (widget.maxIndex - widget.minIndex).toDouble().clamp(
      1.0,
      double.infinity,
    );

    final double minCenter = _padding + _thumbSize / 2;
    final double maxCenter = height - _padding - _thumbSize / 2;
    final double centerRange = (maxCenter - minCenter).clamp(
      1.0,
      double.infinity,
    );

    final double y = localPosition.dy.clamp(minCenter, maxCenter);
    final double t = (maxCenter - y) / centerRange;

    final double newIndexDouble = widget.minIndex + t * totalSteps;
    final int newIndex = newIndexDouble.round().clamp(
      widget.minIndex,
      widget.maxIndex,
    );

    if (newIndex != widget.currentIndex) {
      widget.onIndexChanged(newIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double height = constraints.maxHeight;
        const double trackRight = 8.0;
        const double trackWidth = 14.0;
        final double trackLeft = constraints.maxWidth - trackRight - trackWidth;
        final double connectorWidth = (trackLeft + 2).clamp(
          1.0,
          double.infinity,
        );

        final double minCenter = _padding + _thumbSize / 2;
        final double maxCenter = height - _padding - _thumbSize / 2;
        final double centerRange = (maxCenter - minCenter).clamp(
          1.0,
          double.infinity,
        );

        final double totalSteps = (widget.maxIndex - widget.minIndex)
            .toDouble()
            .clamp(1.0, double.infinity);

        final double t = (widget.currentIndex - widget.minIndex) / totalSteps;
        final double centerY = maxCenter - t * centerRange;

        final double trackTop = minCenter;
        final double trackHeight = centerRange;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (details) {
            _isDragging = true;
            widget.onSlideStart();
            setState(() {});
            _updateFromLocalOffset(details.localPosition, height);
          },
          onVerticalDragUpdate: (details) =>
              _updateFromLocalOffset(details.localPosition, height),
          onVerticalDragEnd: (_) {
            _isDragging = false;
            widget.onSlideEnd();
            setState(() {});
          },
          onVerticalDragCancel: () {
            _isDragging = false;
            widget.onSlideEnd();
            setState(() {});
          },
          onTapDown: (details) {
            _isDragging = true;
            widget.onSlideStart();
            setState(() {});
            _updateFromLocalOffset(details.localPosition, height);
          },
          onTapUp: (_) {
            _isDragging = false;
            widget.onSlideEnd();
            setState(() {});
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: connectorWidth,
                  height: 2,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Color(0xFF1EF17F), Color(0xFFC6A04E)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: trackRight,
                top: trackTop,
                child: Container(
                  width: trackWidth,
                  height: trackHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF1EF17F), Color(0xFFC6A04E)],
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black87,
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutQuad,
                right: trackRight + trackWidth / 2 - _thumbSize / 2,
                top: centerY - _thumbSize / 2,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 120),
                  scale: _isDragging ? 1.08 : 1.0,
                  child: Container(
                    key: const ValueKey('sadaqah-slider-thumb'),
                    width: _thumbSize,
                    height: _thumbSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF1EF17F), Color(0xFFC6A04E)],
                      ),
                      border: Border.all(
                        color: _isDragging
                            ? const Color(0xFFFFFFFF)
                            : const Color(0xFFEFEFEF),
                        width: 2.5,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black54,
                          blurRadius: 14,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.showHint)
                AnimatedBuilder(
                  animation: _hintCtrl,
                  builder: (context, child) {
                    final double easedProgress = Curves.easeInOutCubic
                        .transform(_hintCtrl.value);
                    const double slideHintSize = 76.0;
                    const double slideHintHeight = slideHintSize * 1.2;
                    const double slideDistance = 88.0;
                    const double startOffset =
                        (_thumbSize - slideHintHeight) / 2;
                    final double currentYOffset =
                        startOffset - (easedProgress * slideDistance);
                    final double baseOpacity = _dhofarFadeInOut(
                      _hintCtrl.value,
                      fadeInEnd: 0.14,
                      fadeOutStart: 0.76,
                    );
                    final double opacity = _hintCtrl.value < 0.16
                        ? 0.48 + baseOpacity * 0.52
                        : baseOpacity;
                    final double thumbBaseTop = centerY - _thumbSize / 2;

                    return Positioned(
                      right: -42,
                      top: thumbBaseTop + currentYOffset,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: opacity,
                          child: DhofarSlideGestureHint(
                            key: const ValueKey('sadaqah-slide-gesture-hint'),
                            progress: _hintCtrl.value,
                            size: slideHintSize,
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _DhofarOldSparklePainter extends CustomPainter {
  final double progress;
  final bool active;

  _DhofarOldSparklePainter({required this.progress, required this.active});

  final math.Random _rng = math.Random(11);

  @override
  void paint(Canvas canvas, Size size) {
    if (!active) return;

    final center = Offset(size.width / 2, size.height / 2);
    final baseR = size.shortestSide * 0.47;
    final paint = Paint()..style = PaintingStyle.fill;

    for (int ring = 0; ring < 5; ring++) {
      final count = 26 + ring * 6;
      final ringR = baseR + ring * 10 + progress * 12;

      for (int i = 0; i < count; i++) {
        final theta = (i / count) * 2 * math.pi + progress * (1.6 + ring * 0.3);

        final jitter = (_rng.nextDouble() - .5) * 3.2;
        final pos =
            center +
            Offset(math.cos(theta), math.sin(theta)) * (ringR + jitter);

        final radius = 1.3 + _rng.nextDouble() * (ring == 0 ? 1.7 : 1.2);
        final alpha = (0.95 - ring * 0.14).clamp(0.0, 0.95);

        paint.color = const Color(
          0xFFFFFFFF,
        ).withValues(alpha: alpha * (0.6 + 0.4 * progress));

        canvas.drawCircle(pos, radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DhofarOldSparklePainter old) =>
      old.progress != progress || old.active != active;
}

class _DhofarNewSparklePainter extends CustomPainter {
  final double progress;
  final bool active;

  _DhofarNewSparklePainter({required this.progress, required this.active});

  final math.Random _rng = math.Random(11);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final double baseR = (size.shortestSide / 2) + 6;

    final int dropletCount = active ? 55 : 30;
    final double maxSpread = size.shortestSide * 0.20;

    final Color dropletColor = const Color(0xFF4FC3F7);
    final double baseAlpha = active ? 0.85 : 0.55;

    final Paint dropletPaint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < dropletCount; i++) {
      final double phase = (progress + i * 0.03) % 1.0;
      final double radius = baseR + phase * maxSpread;
      final double angle = _rng.nextDouble() * 2 * math.pi;

      final Offset pos =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);

      final double dropletRadius = 2.0 + phase * 2.3;
      final double opacity = (1.0 - phase) * baseAlpha;

      dropletPaint.color = dropletColor.withValues(alpha: opacity);
      canvas.drawCircle(pos, dropletRadius, dropletPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DhofarNewSparklePainter old) =>
      old.progress != progress || old.active != active;
}
