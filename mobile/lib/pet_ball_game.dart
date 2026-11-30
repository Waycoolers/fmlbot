import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

class PetFetch extends StatefulWidget {
  const PetFetch({
    super.key,
    required this.enabled,
    required this.animate,
    required this.builder,
    this.onStarted,
    this.onFinished,
  });

  final bool enabled;
  final bool animate;
  final Widget Function(BuildContext, double progress, VoidCallback? play)
  builder;
  final VoidCallback? onStarted;
  final VoidCallback? onFinished;

  @override
  State<PetFetch> createState() => _PetFetchState();
}

class _PetFetchState extends State<PetFetch>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1760),
  )..addStatusListener(_statusChanged);

  void _statusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) widget.onFinished?.call();
  }

  void _play() {
    widget.onStarted?.call();
    if (widget.animate && !MediaQuery.disableAnimationsOf(context)) {
      _motion.forward(from: 0);
    } else {
      widget.onFinished?.call();
    }
  }

  @override
  void didUpdateWidget(covariant PetFetch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_motion.isAnimating && (!widget.enabled || !widget.animate)) {
      _motion.reset();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    builder: (context, _) {
      final playing = _motion.isAnimating;
      return widget.builder(
        context,
        playing ? _motion.value : 0,
        widget.enabled && !playing ? _play : null,
      );
    },
  );
}

class PetFetchFrame {
  PetFetchFrame(
    double progress, {
    required Offset mouth,
    required double spriteWidth,
    required double spriteHeight,
    double floorX = 0.48,
    double floorY = 0.857,
  }) {
    double phase(double from, double to) =>
        ((progress * 1760 - from) / (to - from)).clamp(0.0, 1.0);
    final roll = phase(0, 440);
    final chase = Curves.easeInOut.transform(phase(352, 915));
    final lift = phase(915, 1074);
    final carry = Curves.easeInOut.transform(phase(1074, 1566));
    final drop = phase(1566, 1760);
    foxX = floorX + (0.252 - floorX) * (chase - carry);
    final mouthPosition = Offset(
      foxX + (mouth.dx - 0.5) * spriteWidth - 0.036,
      floorY + (mouth.dy - 0.890625) * spriteHeight + 0.055,
    );
    final onFloor = Offset(lerpDouble(0.225, 0.121, roll)!, 0.887);
    final inMouth = Offset.lerp(onFloor, mouthPosition, lift)!;
    ball = Offset.lerp(inMouth, const Offset(0.225, 0.887), drop)!;
    ballScale = lerpDouble(1, 0.82, lift - drop)!;
  }

  late final double foxX;
  late final Offset ball;
  late final double ballScale;
}
