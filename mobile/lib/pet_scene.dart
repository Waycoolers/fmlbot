import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pet_ball_game.dart';
import 'pet_idle.dart';
import 'pet_models.dart';
import 'pet_touch.dart';
import 'pet_visual.dart';
import 'ui.dart';

class PetPortrait extends StatelessWidget {
  const PetPortrait({super.key, this.species, this.animateWhenIdle = false});

  final PetSpecies? species;
  final bool animateWhenIdle;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final source = switch (species) {
        null => 'assets/pet/egg.png',
        PetSpecies.fox => 'assets/pet-reference/img_1.png',
        PetSpecies.puppy => 'assets/pet-reference/img_3.png',
        PetSpecies.wingedDragon => 'assets/pet-reference/img_5.png',
      };
      final image = ResizeImage.resizeIfNeeded(
        (box.maxWidth * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(
          1,
          1024,
        ),
        null,
        AssetImage(source),
      );
      final pet = species;
      if (animateWhenIdle && pet != null) {
        return IdlePetPortrait(image: image, species: pet);
      }
      return Image(image: image, fit: BoxFit.cover, excludeFromSemantics: true);
    },
  );
}

IconData petCareIcon(PetCareAction action) => switch (action) {
  PetCareAction.feed => Icons.restaurant_rounded,
  PetCareAction.play => Icons.sports_baseball_rounded,
  PetCareAction.stroke => Icons.favorite_rounded,
};

class PetScene extends StatelessWidget {
  const PetScene({
    super.key,
    this.species,
    this.items = const {},
    this.reaction,
    this.onHatchFinished,
    this.animateWhenIdle = true,
    this.onStrokeMovement,
    this.onStroke,
    this.canFetch = false,
    this.onFetchStarted,
    this.onFetchFinished,
    this.onLamp,
    this.onRest,
    this.evening = false,
    this.resting = false,
    this.pat = 0,
  });

  final PetSpecies? species;
  final Set<PetItemKind> items;
  final PetCareResult? reaction;
  final VoidCallback? onHatchFinished;
  final bool animateWhenIdle;
  final VoidCallback? onStrokeMovement;
  final VoidCallback? onStroke;
  final bool canFetch;
  final VoidCallback? onFetchStarted;
  final VoidCallback? onFetchFinished;
  final VoidCallback? onLamp;
  final VoidCallback? onRest;
  final bool evening;
  final bool resting;
  final int pat;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final height = (box.maxWidth * 0.86).clamp(216.0, 311.0);
      final portraitSize = math.min(height * 0.82, box.maxWidth * 0.72);
      final animate = !MediaQuery.disableAnimationsOf(context);
      final hatchFinished = onHatchFinished;
      final care = reaction;
      final bounceHeight = switch (care?.action) {
        PetCareAction.play => 16.0,
        PetCareAction.feed => 8.0,
        PetCareAction.stroke => 4.0,
        null => 0.0,
      };

      Widget portrait(PetSpecies? visibleSpecies, {bool idle = false}) =>
          ClipRRect(
            borderRadius: BorderRadius.circular(portraitSize * 0.24),
            child: PetPortrait(
              species: visibleSpecies,
              animateWhenIdle: idle && animateWhenIdle && animate,
            ),
          );

      final art = hatchFinished != null
          ? TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: animate
                  ? const Duration(milliseconds: 1350)
                  : Duration.zero,
              onEnd: hatchFinished,
              builder: (context, t, _) {
                final reveals = t >= 0.42;
                final flash = (1 - (t - 0.42).abs() * 4).clamp(0.0, 1.0);
                return Transform.rotate(
                  angle: reveals ? 0 : math.sin(t * 42) * 0.08,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      portrait(reveals ? species : null),
                      if (flash > 0)
                        Center(
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            color: Colors.white.withValues(alpha: flash),
                            size: portraitSize * 0.6 * flash,
                          ),
                        ),
                    ],
                  ),
                );
              },
            )
          : TweenAnimationBuilder<double>(
              key: ObjectKey(care),
              tween: Tween(begin: 0, end: 1),
              duration: animate && care != null
                  ? const Duration(milliseconds: 650)
                  : Duration.zero,
              child: portrait(species, idle: care == null),
              builder: (context, t, child) {
                final bounce = math.sin(t * math.pi);
                return Transform.translate(
                  offset: Offset(0, -bounceHeight * bounce),
                  child: Transform.scale(
                    scale: 1 + 0.035 * bounce,
                    child: child,
                  ),
                );
              },
            );

      return PetFetch(
        enabled: canFetch,
        animate: animateWhenIdle,
        onStarted: onFetchStarted,
        onFinished: onFetchFinished,
        builder: (context, progress, play) {
          final frame = PetFetchFrame(
            progress,
            mouth: const Offset(0.45, 0.57),
            floorX: 0.5,
            floorY: (portraitSize + 10) / height,
            spriteWidth: portraitSize / box.maxWidth,
            spriteHeight: portraitSize / height,
          );
          final left = box.maxWidth * frame.foxX - portraitSize / 2;
          return ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: SizedBox(
              height: height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColorFiltered(
                    colorFilter: ColorFilter.mode(
                      resting || evening
                          ? const Color(0xFF9C92BA)
                          : Colors.white,
                      BlendMode.modulate,
                    ),
                    child: const CustomPaint(painter: _RoomBackdrop()),
                  ),
                  if (items.contains(PetItemKind.bed))
                    Positioned(
                      right: 20,
                      width: portraitSize * 0.54,
                      bottom: 9,
                      child: const _RoomItem(PetItemKind.bed),
                    ),
                  Positioned(
                    top: 10,
                    left: left,
                    width: portraitSize,
                    height: portraitSize,
                    child: PetStrokeReaction(
                      count: pat,
                      animate: animate,
                      heart: const Offset(0.47, 0.24),
                      child: art,
                    ),
                  ),
                  if (items.contains(PetItemKind.ball))
                    Positioned(
                      left: box.maxWidth * frame.ball.dx - 22,
                      top: height * frame.ball.dy - 28,
                      width: 44 * frame.ballScale,
                      height: 44 * frame.ballScale,
                      child: const PetPicture(
                        'ball',
                        key: ValueKey('pet-room-ball'),
                      ),
                    ),
                  if (items.contains(PetItemKind.starLamp))
                    const Positioned(
                      right: 10,
                      bottom: 26,
                      child: _RoomItem(PetItemKind.starLamp),
                    ),
                  if (play != null)
                    Positioned(
                      left: box.maxWidth * 0.225 - 24,
                      top: height * frame.ball.dy - 30,
                      width: 48,
                      height: 48,
                      child: PetRoomAction(
                        key: const ValueKey('pet-action-ball'),
                        item: PetItemKind.ball,
                        onTap: play,
                      ),
                    ),
                  if (onRest case final VoidCallback rest)
                    Positioned(
                      right: 20,
                      bottom: 5,
                      width: math.max(48.0, portraitSize * 0.54),
                      height: 48,
                      child: PetRoomAction(
                        key: const ValueKey('pet-action-bed'),
                        item: PetItemKind.bed,
                        onTap: rest,
                      ),
                    ),
                  if (onLamp case final VoidCallback lamp)
                    Positioned(
                      right: 8,
                      bottom: 26,
                      width: 48,
                      height: 48,
                      child: PetRoomAction(
                        key: const ValueKey('pet-action-star_lamp'),
                        item: PetItemKind.starLamp,
                        toggled: evening,
                        onTap: lamp,
                      ),
                    ),
                  if (onStroke != null && onStrokeMovement != null)
                    Positioned(
                      key: const ValueKey('pet-stroke-target'),
                      top: 10,
                      left: left,
                      width: portraitSize,
                      height: portraitSize,
                      child: PetStrokeTarget(
                        onMovement: onStrokeMovement!,
                        onStroke: onStroke!,
                      ),
                    ),
                  if (care != null)
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Semantics(
                          liveRegion: true,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Palette.white,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              child: Text(
                                '${care.action.reaction}  +${care.starsAwarded + care.bonusStarsAwarded} ★',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Palette.berry,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _RoomBackdrop extends CustomPainter {
  const _RoomBackdrop();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final floor = size.height * 0.77;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B1141), Color(0xFF593268), Color(0xFF6F456E)],
        ).createShader(rect),
    );
    final floorRect = Rect.fromLTRB(0, floor, size.width, size.height);
    canvas.drawRect(
      floorRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF724A76), Color(0xFF503450)],
        ).createShader(floorRect),
    );
    final trim = Paint()
      ..color = const Color(0x38F5DBE8)
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, floor), Offset(size.width, floor), trim);
    canvas.drawLine(Offset(0, floor + 4), Offset(size.width, floor + 4), trim);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(8), const Radius.circular(20)),
      trim,
    );
    final rug = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 25),
      width: size.width * 0.78,
      height: 40,
    );
    canvas.drawOval(rug, Paint()..color = const Color(0xFF8F6387));
    canvas.drawOval(rug.deflate(4), trim);
  }

  @override
  bool shouldRepaint(covariant _RoomBackdrop oldDelegate) => false;
}

class _RoomItem extends StatelessWidget {
  const _RoomItem(this.item);

  final PetItemKind item;

  @override
  Widget build(BuildContext context) => Semantics(
    key: ValueKey('pet-room-${item.code}'),
    label: item.title,
    child: switch (item) {
      PetItemKind.ball => Container(
        width: 33,
        height: 33,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: Alignment(-0.4, -0.6),
            colors: [Color(0xFFFFF0B2), Color(0xFFF2A273), Color(0xFFBE5A5C)],
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x66402839),
              blurRadius: 5,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(
          Icons.sports_volleyball_rounded,
          size: 26,
          color: Color(0xFF753D60),
        ),
      ),
      PetItemKind.bed => Container(
        height: 34,
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFDEAFCD), Color(0xFF9D587D)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66342139),
              blurRadius: 8,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFE5C5DD),
            border: Border.all(color: const Color(0xFFAC7497)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Center(
            child: Icon(
              Icons.favorite_rounded,
              color: Color(0xFFB37499),
              size: 11,
            ),
          ),
        ),
      ),
      PetItemKind.starLamp => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0xC5FFCE8D),
                  blurRadius: 30,
                  spreadRadius: 3,
                ),
              ],
            ),
            child: const Icon(
              Icons.star_rounded,
              size: 42,
              color: Color(0xFFFFDA8E),
            ),
          ),
          Container(width: 4, height: 13, color: const Color(0xFFE5A97A)),
          Container(
            width: 23,
            height: 5,
            decoration: BoxDecoration(
              color: const Color(0xFFE5A97A),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ],
      ),
    },
  );
}
