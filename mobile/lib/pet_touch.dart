import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'pet_models.dart';

class PetStrokeTarget extends StatelessWidget {
  const PetStrokeTarget({
    super.key,
    this.age,
    this.sleeping = false,
    required this.onMovement,
    required this.onStroke,
  });

  final PetAge? age;
  final bool sleeping;
  final VoidCallback onMovement;
  final VoidCallback onStroke;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Погладить питомца',
    onTap: () {
      onMovement();
      onStroke();
    },
    child: _PetOutline(
      outline: _outlines[sleeping ? 'sleeping' : age?.name],
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: {
          _PetStrokeRecognizer:
              GestureRecognizerFactoryWithHandlers<_PetStrokeRecognizer>(
                _PetStrokeRecognizer.new,
                (recognizer) => recognizer
                  ..onMovement = onMovement
                  ..onStroke = onStroke,
              ),
        },
        child: const SizedBox.expand(),
      ),
    ),
  );
}

class _PetOutline extends SingleChildRenderObjectWidget {
  const _PetOutline({required this.outline, required super.child});

  final Path? outline;

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderPetOutline(outline);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPetOutline renderObject,
  ) {
    renderObject.outline = outline;
  }
}

class _RenderPetOutline extends RenderProxyBox {
  _RenderPetOutline(this.outline);

  Path? outline;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final point = Offset(
      position.dx * 768 / size.width,
      position.dy * 768 / size.height,
    );
    if (outline?.contains(point) == false) return false;
    return super.hitTest(result, position: position);
  }
}

class _PetStrokeRecognizer extends OneSequenceGestureRecognizer {
  _PetStrokeRecognizer()
    : super(allowedButtonsFilter: (buttons) => buttons == kPrimaryButton);

  VoidCallback? onMovement;
  VoidCallback? onStroke;
  int? _pointer;
  Offset _start = Offset.zero;
  bool _moved = false;

  @override
  String get debugDescription => 'pet stroke';

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _pointer == null && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _pointer = event.pointer;
    _start = event.position;
    _moved = false;
    startTrackingPointer(event.pointer, event.transform);
    // A contact on the silhouette belongs to the pet before either drag moves.
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent &&
        !_moved &&
        (event.position - _start).distanceSquared >= 12 * 12) {
      _moved = true;
      onMovement?.call();
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      final stroke = _moved && event is PointerUpEvent;
      _stop(event.pointer);
      if (stroke) onStroke?.call();
    }
  }

  @override
  void rejectGesture(int pointer) {
    if (_pointer == pointer) _stop(pointer);
  }

  void _stop(int pointer) {
    _pointer = null;
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}
}

// Silhouettes from the designer's 768 x 768 sprite frames.
final _outlines = <String, Path>{
  'baby': Path()
    ..addPolygon(const [
      Offset(279, 304),
      Offset(302, 308),
      Offset(349, 341),
      Offset(386, 318),
      Offset(430, 317),
      Offset(464, 340),
      Offset(472, 356),
      Offset(471, 386),
      Offset(531, 389),
      Offset(555, 403),
      Offset(544, 463),
      Offset(526, 490),
      Offset(496, 511),
      Offset(501, 530),
      Offset(495, 539),
      Offset(535, 531),
      Offset(559, 538),
      Offset(583, 561),
      Offset(595, 617),
      Offset(570, 666),
      Offset(538, 678),
      Offset(473, 671),
      Offset(450, 680),
      Offset(374, 683),
      Offset(292, 679),
      Offset(273, 667),
      Offset(266, 642),
      Offset(290, 620),
      Offset(293, 573),
      Offset(309, 551),
      Offset(251, 512),
      Offset(234, 469),
      Offset(259, 446),
      Offset(244, 409),
      Offset(244, 371),
      Offset(259, 323),
    ], true),
  'grown': Path()
    ..addPolygon(const [
      Offset(234, 172),
      Offset(283, 191),
      Offset(313, 219),
      Offset(351, 199),
      Offset(381, 205),
      Offset(381, 196),
      Offset(396, 199),
      Offset(430, 224),
      Offset(439, 265),
      Offset(475, 257),
      Offset(539, 264),
      Offset(544, 303),
      Offset(523, 356),
      Offset(493, 394),
      Offset(465, 409),
      Offset(469, 435),
      Offset(434, 467),
      Offset(457, 471),
      Offset(448, 491),
      Offset(452, 510),
      Offset(481, 512),
      Offset(503, 494),
      Offset(509, 469),
      Offset(519, 470),
      Offset(505, 449),
      Offset(480, 451),
      Offset(485, 427),
      Offset(509, 395),
      Offset(537, 383),
      Offset(583, 382),
      Offset(622, 402),
      Offset(661, 454),
      Offset(673, 502),
      Offset(662, 575),
      Offset(627, 626),
      Offset(572, 650),
      Offset(512, 638),
      Offset(504, 670),
      Offset(489, 679),
      Offset(437, 674),
      Offset(434, 658),
      Offset(449, 637),
      Offset(418, 619),
      Offset(397, 663),
      Offset(383, 672),
      Offset(326, 669),
      Offset(302, 682),
      Offset(250, 674),
      Offset(250, 653),
      Offset(276, 637),
      Offset(294, 588),
      Offset(258, 583),
      Offset(233, 563),
      Offset(202, 563),
      Offset(189, 545),
      Offset(204, 506),
      Offset(239, 492),
      Offset(245, 471),
      Offset(268, 454),
      Offset(212, 418),
      Offset(185, 377),
      Offset(184, 359),
      Offset(210, 339),
      Offset(194, 301),
      Offset(194, 244),
      Offset(208, 198),
    ], true),
  'adult': Path()
    ..addPolygon(const [
      Offset(201, 69),
      Offset(250, 91),
      Offset(288, 123),
      Offset(335, 93),
      Offset(334, 85),
      Offset(369, 79),
      Offset(399, 86),
      Offset(421, 109),
      Offset(428, 106),
      Offset(445, 154),
      Offset(522, 138),
      Offset(550, 148),
      Offset(552, 184),
      Offset(538, 234),
      Offset(505, 290),
      Offset(468, 317),
      Offset(475, 339),
      Offset(468, 355),
      Offset(428, 380),
      Offset(371, 391),
      Offset(388, 403),
      Offset(458, 385),
      Offset(462, 395),
      Offset(452, 412),
      Offset(458, 430),
      Offset(507, 442),
      Offset(522, 428),
      Offset(525, 408),
      Offset(533, 416),
      Offset(537, 409),
      Offset(515, 383),
      Offset(483, 386),
      Offset(485, 363),
      Offset(506, 328),
      Offset(542, 309),
      Offset(582, 303),
      Offset(641, 321),
      Offset(682, 358),
      Offset(711, 403),
      Offset(722, 460),
      Offset(710, 540),
      Offset(684, 588),
      Offset(653, 617),
      Offset(600, 634),
      Offset(554, 626),
      Offset(550, 675),
      Offset(491, 677),
      Offset(482, 668),
      Offset(483, 651),
      Offset(494, 639),
      Offset(486, 604),
      Offset(475, 588),
      Offset(448, 575),
      Offset(416, 660),
      Offset(401, 669),
      Offset(355, 668),
      Offset(344, 658),
      Offset(345, 645),
      Offset(374, 625),
      Offset(384, 598),
      Offset(383, 584),
      Offset(363, 570),
      Offset(330, 676),
      Offset(274, 682),
      Offset(258, 674),
      Offset(255, 660),
      Offset(284, 619),
      Offset(294, 557),
      Offset(289, 545),
      Offset(230, 672),
      Offset(181, 676),
      Offset(162, 668),
      Offset(164, 644),
      Offset(194, 622),
      Offset(210, 566),
      Offset(216, 497),
      Offset(207, 433),
      Offset(216, 399),
      Offset(250, 371),
      Offset(184, 326),
      Offset(160, 289),
      Offset(163, 264),
      Offset(184, 253),
      Offset(163, 212),
      Offset(160, 151),
      Offset(176, 92),
    ], true),
  'sleeping': Path()
    ..addPolygon(const [
      Offset(72, 355),
      Offset(93, 328),
      Offset(142, 307),
      Offset(186, 312),
      Offset(213, 282),
      Offset(246, 267),
      Offset(286, 267),
      Offset(321, 282),
      Offset(349, 249),
      Offset(389, 224),
      Offset(416, 226),
      Offset(439, 250),
      Offset(451, 282),
      Offset(451, 341),
      Offset(483, 334),
      Offset(520, 329),
      Offset(562, 336),
      Offset(595, 355),
      Offset(624, 392),
      Offset(636, 430),
      Offset(637, 477),
      Offset(623, 512),
      Offset(604, 544),
      Offset(574, 567),
      Offset(536, 584),
      Offset(482, 596),
      Offset(433, 599),
      Offset(390, 591),
      Offset(349, 578),
      Offset(314, 546),
      Offset(279, 548),
      Offset(236, 543),
      Offset(209, 526),
      Offset(180, 516),
      Offset(165, 492),
      Offset(175, 457),
      Offset(146, 446),
      Offset(116, 430),
      Offset(89, 409),
      Offset(72, 379),
    ], true),
};
