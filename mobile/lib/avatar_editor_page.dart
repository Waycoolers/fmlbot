import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as image;

import 'fml_service.dart';
import 'models.dart';
import 'ui.dart';

class AvatarEditorPage extends StatefulWidget {
  const AvatarEditorPage({
    super.key,
    required this.profile,
    required this.service,
  });

  final Profile profile;
  final FmlService service;

  @override
  State<AvatarEditorPage> createState() => _AvatarEditorPageState();
}

class _AvatarEditorPageState extends State<AvatarEditorPage> {
  Avatar? _choice;
  bool _busy = false;
  String? _error;

  Future<void> _save(AvatarPreset? preset) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      if (preset == null) _choice = null;
    });
    try {
      final profile = await widget.service.chooseAvatar(preset);
      if (mounted) Navigator.of(context).pop(profile);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = preset == null
              ? 'Не удалось удалить аватарку. Попробуй ещё раз.'
              : errorMessage(error),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final accepted = await confirm(
      context,
      'Удалить аватарку?',
      'После удаления в профиле будут видны твои инициалы.',
      'Удалить',
    );
    if (mounted && accepted) await _save(null);
  }

  Future<void> _choosePhoto() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Изображения',
            extensions: ['jpg', 'jpeg', 'png', 'webp'],
            mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
            uniformTypeIdentifiers: [
              'public.jpeg',
              'public.png',
              'org.webmproject.webp',
            ],
          ),
        ],
      );
      if (file == null || !mounted) return;
      if (await file.length() > 5 * 1024 * 1024) {
        throw const AppError('Выберите фото размером до 5 МиБ.');
      }
      final photo = await _readPhoto(await file.readAsBytes());
      if (!mounted) {
        photo.dispose();
        return;
      }
      final saved = await Navigator.of(context).push<Profile>(
        MaterialPageRoute(
          builder: (_) =>
              _CropAvatarPage(photo: photo, service: widget.service),
        ),
      );
      if (mounted && saved != null) Navigator.of(context).pop(saved);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<ui.Image> _readPhoto(Uint8List bytes) async {
    if (bytes.length > 5 * 1024 * 1024) {
      throw const AppError('Выберите фото размером до 5 МиБ.');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      if (descriptor.width > 4096 || descriptor.height > 4096) {
        throw const AppError(
          'Выберите фото до 4096 пикселей по каждой стороне.',
        );
      }
      codec = await descriptor.instantiateCodec();
      return (await codec.getNextFrame()).image;
    } on AppError {
      rethrow;
    } catch (_) {
      throw const AppError(
        'Не удалось открыть фото. Выберите JPEG, PNG или WebP.',
      );
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile.withAvatar(_choice ?? widget.profile.avatar);
    return Scaffold(
      appBar: AppBar(title: const Text('Аватар')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Row(
                  children: [
                    AccountAvatar(profile, service: widget.service, size: 64),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(profile.username, style: titleStyle(25)),
                    ),
                  ],
                ),
                if (widget.profile.avatar.hasImage)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _busy ? null : _remove,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Удалить аватарку'),
                    ),
                  ),
                const SizedBox(height: 12),
                Surface(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final preset in AvatarPreset.values)
                        ChoiceChip(
                          label: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AccountAvatar(
                                profile.withAvatar(Avatar.ready(preset)),
                                service: widget.service,
                                size: 56,
                              ),
                              Text(preset.title),
                            ],
                          ),
                          selected: profile.avatar.preset == preset,
                          showCheckmark: false,
                          onSelected: _busy
                              ? null
                              : (_) => setState(() {
                                  _choice = Avatar.ready(preset);
                                  _error = null;
                                }),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _choosePhoto,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('Выбрать фото из галереи'),
                ),
                if (_error case final String error) ErrorText(error),
                FilledButton(
                  onPressed: _busy || _choice == null
                      ? null
                      : () => _save(_choice!.preset),
                  child: Text(_busy ? 'Подождите…' : 'Сохранить'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CropAvatarPage extends StatefulWidget {
  const _CropAvatarPage({required this.photo, required this.service});

  final ui.Image photo;
  final FmlService service;

  @override
  State<_CropAvatarPage> createState() => _CropAvatarPageState();
}

class _CropAvatarPageState extends State<_CropAvatarPage> {
  late Offset _center = Offset(widget.photo.width / 2, widget.photo.height / 2);
  double _zoom = 1;
  double _initialZoom = 1;
  Offset _anchor = Offset.zero;
  bool _busy = false;
  String? _error;

  double _span(double zoom) =>
      math.min(widget.photo.width, widget.photo.height) / zoom;

  Rect get _crop {
    final side = _span(_zoom);
    return Rect.fromCenter(center: _center, width: side, height: side);
  }

  void _setCrop(double zoom, Offset center) {
    final half = _span(zoom) / 2;
    setState(() {
      _zoom = zoom;
      _center = Offset(
        center.dx.clamp(half, widget.photo.width - half),
        center.dy.clamp(half, widget.photo.height - half),
      );
    });
  }

  Future<void> _savePhoto() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      const size = 256;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      _paintCrop(canvas, const Size.square(256), widget.photo, _crop);
      final picture = recorder.endRecording();
      final ui.Image frame;
      try {
        frame = await picture.toImage(size, size);
      } finally {
        picture.dispose();
      }
      final ByteData? pixels;
      try {
        pixels = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
      } finally {
        frame.dispose();
      }
      if (!mounted) return;
      if (pixels == null) throw const AppError('Не удалось подготовить фото.');
      final jpeg = image.encodeJpg(
        image.Image.fromBytes(
          width: size,
          height: size,
          bytes: pixels.buffer,
          bytesOffset: pixels.offsetInBytes,
          numChannels: 4,
          order: image.ChannelOrder.rgba,
        ),
        quality: 90,
      );
      final profile = await widget.service.uploadAvatar(jpeg, 'image/jpeg');
      if (mounted) Navigator.of(context).pop(profile);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    widget.photo.dispose();
    super.dispose();
  }

  Widget _preview(double side) => SizedBox.square(
    dimension: side,
    child: GestureDetector(
      onScaleStart: _busy
          ? null
          : (details) {
              _initialZoom = _zoom;
              _anchor =
                  _crop.topLeft + details.localFocalPoint / side * _span(_zoom);
            },
      onScaleUpdate: _busy
          ? null
          : (details) {
              final zoom = (_initialZoom * details.scale).clamp(1.0, 4.0);
              final relative =
                  details.localFocalPoint / side - const Offset(0.5, 0.5);
              _setCrop(zoom, _anchor - relative * _span(zoom));
            },
      child: ClipOval(
        child: CustomPaint(painter: _AvatarCropPainter(widget.photo, _crop)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Кадрирование')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: LayoutBuilder(
              builder: (context, box) {
                final side = math.max(
                  0.0,
                  math.min(box.maxWidth - 32, box.maxHeight * 0.58),
                );
                return Column(
                  children: [
                    const SizedBox(height: 12),
                    _preview(side),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                        children: [
                          const Text(
                            'Перетащите фото, чтобы выбрать область в круге.',
                            style: mutedText,
                          ),
                          Slider(
                            min: 1,
                            max: 4,
                            value: _zoom,
                            semanticFormatterCallback: (value) =>
                                'Масштаб ${(value * 100).round()}%',
                            onChanged: _busy
                                ? null
                                : (value) => _setCrop(value, _center),
                          ),
                          if (_error case final String error) ErrorText(error),
                          FilledButton(
                            onPressed: _busy ? null : _savePhoto,
                            child: Text(
                              _busy ? 'Сохраняем…' : 'Сохранить фото',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

void _paintCrop(Canvas canvas, Size size, ui.Image photo, Rect crop) {
  final bounds = Offset.zero & size;
  canvas.drawRect(bounds, Paint()..color = Colors.white);
  canvas.drawImageRect(
    photo,
    crop,
    bounds,
    Paint()..filterQuality = FilterQuality.medium,
  );
}

class _AvatarCropPainter extends CustomPainter {
  const _AvatarCropPainter(this.photo, this.crop);

  final ui.Image photo;
  final Rect crop;

  @override
  void paint(Canvas canvas, Size size) => _paintCrop(canvas, size, photo, crop);

  @override
  bool shouldRepaint(_AvatarCropPainter oldDelegate) =>
      oldDelegate.photo != photo || oldDelegate.crop != crop;
}
