import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'pet_models.dart';

class IdlePetPortrait extends StatefulWidget {
  const IdlePetPortrait({
    super.key,
    required this.image,
    required this.species,
    this.age,
  });

  final ImageProvider image;
  final PetSpecies species;
  final PetAge? age;

  @override
  State<IdlePetPortrait> createState() => _IdlePetPortraitState();
}

class _IdlePetPortraitState extends State<IdlePetPortrait>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  late final ImageStreamListener _imageListener = ImageStreamListener(_onImage);
  ImageStream? _stream;
  ImageInfo? _frame;
  Timer? _rest;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1850),
    )..addStatusListener(_onMotionStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImage();
  }

  @override
  void didUpdateWidget(covariant IdlePetPortrait oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _resolveImage();
  }

  void _resolveImage() {
    final stream = widget.image.resolve(createLocalImageConfiguration(context));
    if (_stream?.key == stream.key) return;
    _stream?.removeListener(_imageListener);
    _stream = stream;
    stream.addListener(_imageListener);
  }

  void _onImage(ImageInfo frame, bool synchronousCall) {
    final previous = _frame;
    _frame = frame;
    if (!synchronousCall) setState(() {});
    if (previous == null) {
      _rest = Timer(const Duration(milliseconds: 850), _startMotion);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
  }

  void _startMotion() => _motion.forward(from: 0);

  void _onMotionStatus(AnimationStatus status) {
    if (status.isCompleted) {
      _rest = Timer(const Duration(milliseconds: 3400), _startMotion);
    }
  }

  @override
  void dispose() {
    _rest?.cancel();
    _motion.dispose();
    _stream?.removeListener(_imageListener);
    _frame?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frame = _frame;
    // AnimatedSwitcher gives its children loose constraints.
    return SizedBox.expand(
      child: frame == null
          ? null
          : RepaintBoundary(
              child: CustomPaint(
                painter: _IdlePetPainter(
                  frame.image,
                  widget.species,
                  _motion,
                  widget.age,
                ),
              ),
            ),
    );
  }
}

class _IdlePetPainter extends CustomPainter {
  _IdlePetPainter(this.image, this.species, this.motion, this.age)
    : super(repaint: motion);

  final ui.Image image;
  final PetSpecies species;
  final Animation<double> motion;
  final PetAge? age;

  // The outer vertices stay fixed. The interior follows the pet's silhouette.
  static const _segments = 16;
  static const _stride = _segments + 1;
  static final _points = [
    for (var row = 0; row <= _segments; row++)
      for (var col = 0; col <= _segments; col++)
        Offset(col / _segments, row / _segments),
  ];
  static final _indices = [
    for (var row = 0; row < _segments; row++)
      for (var col = 0; col < _segments; col++) ...[
        row * _stride + col,
        row * _stride + col + 1,
        (row + 1) * _stride + col,
        row * _stride + col + 1,
        (row + 1) * _stride + col + 1,
        (row + 1) * _stride + col,
      ],
  ];

  late final _breath = [
    for (final point in _points)
      _influence(point, switch (age) {
        PetAge.baby => const Offset(352 / 768, 592 / 768),
        PetAge.grown => const Offset(329 / 768, 536 / 768),
        PetAge.adult => const Offset(306 / 768, 476 / 768),
        null => const Offset(0.47, 0.48),
      }, age == null ? const Size(0.37, 0.44) : const Size(0.32, 0.18)),
  ];
  late final _gesture = [for (final point in _points) _gestureAt(point)];
  late final _source = Rect.fromLTWH(
    0,
    0,
    image.width.toDouble(),
    image.height.toDouble(),
  );
  late final _textureCoordinates = [
    for (final point in _points)
      Offset(point.dx * image.width, point.dy * image.height),
  ];
  final _imagePaint = Paint()..filterQuality = FilterQuality.low;
  late final _meshPaint = Paint()
    ..shader = ui.ImageShader(
      image,
      TileMode.clamp,
      TileMode.clamp,
      Matrix4.identity().storage,
      filterQuality: FilterQuality.low,
    );

  static double _influence(Offset point, Offset center, Size radius) {
    final x = (point.dx - center.dx) / radius.width;
    final y = (point.dy - center.dy) / radius.height;
    final falloff = math.max(0.0, 1 - x * x - y * y);
    return falloff * falloff;
  }

  Offset _gestureAt(Offset point) => switch (species) {
    PetSpecies.fox =>
      const Offset(0.022, -0.056) *
          _influence(point, switch (age) {
            PetAge.baby => const Offset(534 / 768, 609 / 768),
            PetAge.grown => const Offset(590 / 768, 523 / 768),
            PetAge.adult => const Offset(612 / 768, 450 / 768),
            null => const Offset(0.80, 0.77),
          }, const Size(0.18, 0.21)),
    PetSpecies.puppy =>
      const Offset(0.039, 0.008) *
          _influence(point, const Offset(0.46, 0.34), const Size(0.38, 0.31)),
    PetSpecies.wingedDragon => Offset(
      0,
      -0.069 *
          (_influence(point, const Offset(0.17, 0.61), const Size(0.17, 0.18)) +
              _influence(
                point,
                const Offset(0.83, 0.61),
                const Size(0.17, 0.18),
              )),
    ),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final t = motion.value;
    if (t == 0 || t == 1) {
      canvas.drawImageRect(image, _source, Offset.zero & size, _imagePaint);
      return;
    }

    final breath = math.sin(t * math.pi);
    final sway = math.sin(t * 2 * math.pi) * breath;
    final positions = [
      for (var i = 0; i < _points.length; i++)
        Offset(
          (_points[i].dx + _gesture[i].dx * sway) * size.width,
          (_points[i].dy -
                  0.021 * _breath[i] * breath +
                  _gesture[i].dy * sway) *
              size.height,
        ),
    ];
    final vertices = ui.Vertices(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: _textureCoordinates,
      indices: _indices,
    );
    canvas.drawVertices(vertices, BlendMode.src, _meshPaint);
    vertices.dispose();
  }

  @override
  bool shouldRepaint(covariant _IdlePetPainter oldDelegate) =>
      image != oldDelegate.image ||
      species != oldDelegate.species ||
      age != oldDelegate.age ||
      motion != oldDelegate.motion;
}
