import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pet_ball_game.dart';
import 'pet_idle.dart';
import 'pet_models.dart';
import 'pet_touch.dart';
import 'ui.dart';

const _assetRoot = 'assets/pet/visual_v1/';
const petSouvenirs = {
  'map_fragment',
  'glowing_shell',
  'paper_boat',
  'tiny_lantern',
  'wind_bell',
  'glass_light',
  'boat_coin',
  'star_garland',
};

String petAsset(String id) => '$_assetRoot$id.webp';

class PetPicture extends StatelessWidget {
  const PetPicture(
    this.asset, {
    super.key,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
  });

  final String asset;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Image.asset(
    petAsset(asset),
    fit: fit,
    alignment: alignment,
    excludeFromSemantics: true,
  );
}

class PetKeepsake extends StatelessWidget {
  const PetKeepsake(this.contentId, {super.key, this.size = 62});

  final String contentId;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: petSouvenirs.contains(contentId)
        ? PetPicture(contentId)
        : const Icon(Icons.auto_awesome_outlined, color: Palette.plum),
  );
}

class PetLandscape extends StatelessWidget {
  const PetLandscape(this.round, {super.key});

  final PetRound round;

  @override
  Widget build(BuildContext context) {
    final lighthouse = round.game == PetGame.lighthouse;
    final place = round.moves.firstOrNull?.answers.firstOrNull?.optionId;
    final alignment = switch (round.chapterId) {
      'shore_road' => const Alignment(-1, 0),
      'window_light' => const Alignment(1, 0),
      _ => Alignment.center,
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 1.6,
        child: PetPicture(
          lighthouse
              ? 'lighthouse_bay'
              : place == 'garden'
              ? 'walk_garden'
              : 'walk_pond',
          fit: BoxFit.cover,
          alignment: alignment,
        ),
      ),
    );
  }
}

class PetHabitat extends StatelessWidget {
  const PetHabitat({
    super.key,
    required this.age,
    required this.items,
    required this.shelf,
    required this.animate,
    this.onHatchFinished,
    this.onStrokeMovement,
    this.onStroke,
    this.onShelf,
    this.canFetch = false,
    this.onFetchStarted,
    this.onFetchFinished,
    this.onLamp,
    this.onRest,
    this.evening = false,
    this.resting = false,
    this.pat = 0,
  });

  final PetAge? age;
  final Set<PetItemKind> items;
  final List<PetAlbumEntry> shelf;
  final bool animate;
  final VoidCallback? onHatchFinished;
  final VoidCallback? onStrokeMovement;
  final VoidCallback? onStroke;
  final VoidCallback? onShelf;
  final bool canFetch;
  final VoidCallback? onFetchStarted;
  final VoidCallback? onFetchFinished;
  final VoidCallback? onLamp;
  final VoidCallback? onRest;
  final bool evening;
  final bool resting;
  final int pat;

  @override
  Widget build(BuildContext context) => PetFetch(
    enabled: canFetch,
    animate: animate,
    onStarted: onFetchStarted,
    onFinished: onFetchFinished,
    builder: (context, progress, play) => LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = w / 1.3825;
        final motion = !MediaQuery.disableAnimationsOf(context);
        final sleeping = resting && age != null;
        final sprite = sleeping ? 0.48 * w : 0.96 * h;
        final floor = sleeping ? 0.904 : 0.857;
        final hasBed = items.contains(PetItemKind.bed);
        final hasLamp = items.contains(PetItemKind.starLamp);
        final shelfItems = shelf
            .where((entry) => petSouvenirs.contains(entry.contentId))
            .take(hasLamp ? 2 : 3);
        const shelfX = [0.713, 0.813, 0.921];
        final frame = PetFetchFrame(
          progress,
          mouth: switch (age) {
            PetAge.grown => const Offset(302 / 768, 444 / 768),
            PetAge.adult => const Offset(299 / 768, 354 / 768),
            _ => const Offset(354 / 768, 533 / 768),
          },
          spriteWidth: sprite / w,
          spriteHeight: sprite / h,
        );
        final actorX = sleeping ? 0.72 : frame.foxX;
        const support = Alignment(0, 0.78125);
        final actorLeft = actorX * w - sprite / 2;
        final actorTop = floor * h - 0.890625 * sprite;
        final movement = onStrokeMovement;
        final stroke = onStroke;

        Widget prop(String id, Offset anchor, double side) => Positioned(
          left: anchor.dx * w - side / 2,
          top: anchor.dy * h - 0.8984375 * side,
          width: side,
          height: side,
          child: PetPicture(id, key: ValueKey('pet-room-$id')),
        );

        Widget action(
          Offset center,
          Size extent,
          PetItemKind item,
          VoidCallback action, {
          bool? toggled,
        }) {
          final width = math.max(48.0, w * extent.width);
          final height = math.max(48.0, h * extent.height);
          final left = center.dx * w - width / 2;
          final top = center.dy * h - height / 2;
          return Positioned(
            left: left,
            top: top,
            width: width,
            height: height,
            child: PetRoomAction(
              key: ValueKey('pet-action-${item.code}'),
              item: item,
              toggled: toggled,
              onTap: action,
            ),
          );
        }

        Widget fox({bool idle = false}) {
          final stage = age ?? PetAge.baby;
          final source = ResizeImage.resizeIfNeeded(
            (sprite * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(
              1,
              768,
            ),
            null,
            AssetImage(
              petAsset(sleeping ? 'fox_sleep_bed' : 'fox_${stage.name}'),
            ),
          );
          return idle && motion && animate && !sleeping
              ? IdlePetPortrait(
                  image: source,
                  species: PetSpecies.fox,
                  age: stage,
                  key: ValueKey(stage),
                )
              : Image(
                  image: source,
                  fit: BoxFit.contain,
                  key: sleeping
                      ? const ValueKey('fox-sleeping')
                      : ValueKey(stage),
                  excludeFromSemantics: true,
                  gaplessPlayback: true,
                );
        }

        Widget actor = age == null
            ? const PetPicture('egg_nest')
            : motion && animate && !sleeping && progress == 0
            ? AnimatedSwitcher(
                duration: const Duration(milliseconds: 540),
                child: fox(idle: true),
              )
            : fox();
        if (onHatchFinished != null) {
          actor = TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: motion
                ? const Duration(milliseconds: 1100)
                : Duration.zero,
            onEnd: onHatchFinished,
            builder: (context, t, child) {
              final reveal = ((t - 0.527) / 0.19).clamp(0.0, 1.0);
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (reveal < 1)
                    Opacity(
                      opacity: 1 - reveal,
                      child: Transform.rotate(
                        angle: math.sin(t * 32) * (1 - reveal) * 0.0698,
                        alignment: support,
                        child: const PetPicture('egg_nest'),
                      ),
                    ),
                  if (reveal > 0)
                    Opacity(
                      opacity: reveal,
                      child: Transform.scale(
                        scale: 1 + 0.04 * (1 - t),
                        alignment: support,
                        child: child,
                      ),
                    ),
                  if (reveal > 0 && reveal < 1)
                    Center(
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        color: Palette.white.withValues(
                          alpha: math.sin(reveal * math.pi),
                        ),
                        size: 35,
                      ),
                    ),
                ],
              );
            },
            child: fox(),
          );
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: SizedBox(
            height: h,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    sleeping
                        ? const Color(0xFF9280A4)
                        : evening
                        ? const Color(0xFFB6A4CB)
                        : Colors.white,
                    BlendMode.modulate,
                  ),
                  child: const PetPicture('home_room', fit: BoxFit.cover),
                ),
                if (evening && hasLamp)
                  Positioned(
                    top: h * 0.05,
                    left: w * 0.62,
                    width: w * 0.57,
                    height: w * 0.57,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            Color(sleeping ? 0x80FFD78C : 0xB8FFD78C),
                            const Color(0x00FFD78C),
                          ],
                        ),
                      ),
                    ),
                  ),
                for (final (index, entry) in shelfItems.indexed)
                  prop(entry.contentId, Offset(shelfX[index], 0.436), w * 0.12),
                if (onShelf != null)
                  Positioned(
                    top: h * 0.27,
                    left: w * 0.66,
                    width: w * (hasLamp ? 0.22 : 0.31),
                    height: math.max(48, h * 0.20),
                    child: Semantics(
                      button: true,
                      label: 'Полка',
                      child: GestureDetector(
                        onTap: onShelf,
                        behavior: HitTestBehavior.opaque,
                      ),
                    ),
                  ),
                if (hasLamp)
                  prop('star_lamp', const Offset(0.921, 0.436), w * 0.12),
                if (hasBed && !sleeping)
                  prop('bed', const Offset(0.72, 0.904), w * 0.41),
                if (!sleeping)
                  Positioned(
                    left: actorX * w - sprite * 0.24,
                    top: floor * h - sprite * 0.015,
                    width: sprite * 0.48,
                    height: sprite * 0.055,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        boxShadow: const [
                          BoxShadow(color: Color(0x26743C45), blurRadius: 12),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  left: actorLeft,
                  top: actorTop,
                  width: sprite,
                  height: sprite,
                  child: PetStrokeReaction(
                    count: pat,
                    animate: motion && animate,
                    heart: switch (age) {
                      _ when sleeping => const Offset(0.43, 0.39),
                      PetAge.adult => const Offset(306 / 768, 141 / 768),
                      PetAge.grown => const Offset(326 / 768, 225 / 768),
                      _ => const Offset(366 / 768, 353 / 768),
                    },
                    child: actor,
                  ),
                ),
                if (items.contains(PetItemKind.ball))
                  prop('ball', frame.ball, w * 0.145 * frame.ballScale),
                if (play != null)
                  action(
                    const Offset(0.225, 0.81),
                    const Size(0.15, 0.2),
                    PetItemKind.ball,
                    play,
                  ),
                if (onRest case final VoidCallback rest)
                  action(
                    const Offset(0.72, 0.83),
                    const Size(0.40, 0.20),
                    PetItemKind.bed,
                    rest,
                  ),
                if (onLamp case final VoidCallback lamp)
                  action(
                    const Offset(0.92, 0.365),
                    const Size(0.15, 0.20),
                    PetItemKind.starLamp,
                    lamp,
                    toggled: evening,
                  ),
                if (movement != null && stroke != null && age != null)
                  Positioned(
                    key: const ValueKey('pet-stroke-target'),
                    left: actorLeft,
                    top: actorTop,
                    width: sprite,
                    height: sprite,
                    child: PetStrokeTarget(
                      age: age,
                      sleeping: sleeping,
                      onMovement: movement,
                      onStroke: stroke,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class PetStrokeReaction extends StatelessWidget {
  const PetStrokeReaction({
    super.key,
    required this.count,
    required this.animate,
    required this.heart,
    required this.child,
  });

  final int count;
  final bool animate;
  final Offset heart;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(count),
      tween: Tween(begin: 0, end: animate ? 1 : 0),
      duration: animate ? const Duration(milliseconds: 520) : Duration.zero,
      child: child,
      builder: (context, t, child) => LayoutBuilder(
        builder: (context, box) {
          final lift = math.sin(t * math.pi);
          return Stack(
            fit: StackFit.expand,
            children: [
              Transform.translate(
                offset: Offset(0, -3 * lift),
                child: Transform.rotate(
                  angle: -0.035 * lift,
                  alignment: const Alignment(0, 0.78125),
                  child: child,
                ),
              ),
              if (t < 1)
                Positioned(
                  left: box.maxWidth * heart.dx,
                  top: box.maxHeight * heart.dy - 17 * t - 10,
                  child: Icon(
                    Icons.favorite,
                    key: const ValueKey('pet-stroke-reaction'),
                    size: 17,
                    color: const Color(0xFFCC6385).withValues(alpha: 1 - t),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class PetRoomAction extends StatelessWidget {
  const PetRoomAction({
    super.key,
    required this.item,
    required this.onTap,
    this.toggled,
  });

  final PetItemKind item;
  final VoidCallback onTap;
  final bool? toggled;

  @override
  Widget build(BuildContext context) => Semantics(
    label: item.roomAction,
    button: toggled == null,
    toggled: toggled,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onTap,
      child: const SizedBox.expand(),
    ),
  );
}
