import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_constants.dart';

Future<ui.Image> decodeProfilePhoto(XFile file) async {
  if (await file.length() > 24 * 1024 * 1024) throw const FormatException();
  final buffer = await ui.ImmutableBuffer.fromUint8List(
    await file.readAsBytes(),
  );
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > 80 * 1000 * 1000) {
        throw const FormatException();
      }
      final scale = math.min(
        1.0,
        1600 / math.max(descriptor.width, descriptor.height),
      );
      final codec = await descriptor.instantiateCodec(
        targetWidth: math.max(1, (descriptor.width * scale).round()),
        targetHeight: math.max(1, (descriptor.height * scale).round()),
      );
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

class ProfileCropPage extends StatefulWidget {
  const ProfileCropPage({super.key, required this.image});

  final ui.Image image;

  @override
  State<ProfileCropPage> createState() => _ProfileCropPageState();
}

class _ProfileCropPageState extends State<ProfileCropPage> {
  Offset _center = Offset.zero;
  double _zoom = 1;
  double _gestureZoom = 1;
  Offset _lastFocal = Offset.zero;
  bool _saving = false;
  bool _error = false;

  Rect get _source {
    final image = widget.image;
    final side = math.min(image.width, image.height) / _zoom;
    final center = Offset(image.width / 2, image.height / 2) + _center;
    return Rect.fromLTWH(
      (center.dx - side / 2).clamp(0, image.width - side).toDouble(),
      (center.dy - side / 2).clamp(0, image.height - side).toDouble(),
      side,
      side,
    );
  }

  void _update(double zoom, Offset shift) {
    setState(() {
      _zoom = zoom.clamp(1, 5);
      _center += shift;
      final source = _source;
      _center =
          source.center -
          Offset(widget.image.width / 2, widget.image.height / 2);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const bounds = Rect.fromLTWH(0, 0, 256, 256);
      canvas.drawRect(bounds, Paint()..color = CupertinoColors.white);
      canvas.drawImageRect(
        widget.image,
        _source,
        bounds,
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      try {
        final output = await picture.toImage(256, 256);
        try {
          final bytes = (await output.toByteData(
            format: ui.ImageByteFormat.png,
          ))?.buffer.asUint8List();
          if (bytes == null || bytes.length > 280 * 1024) {
            throw const FormatException();
          }
          if (mounted) Navigator.pop<Uint8List>(context, bytes);
        } finally {
          output.dispose();
        }
      } finally {
        picture.dispose();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
    navigationBar: CupertinoNavigationBar(
      middle: const Text('Crop Photo'),
      leading: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      trailing: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: _saving ? null : _save,
        child: _saving
            ? const CupertinoActivityIndicator()
            : const Text('Use Photo'),
      ),
    ),
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (context, constraints) => Semantics(
                      label: 'Circular photo crop preview',
                      child: GestureDetector(
                        onScaleStart: (details) {
                          _gestureZoom = _zoom;
                          _lastFocal = details.localFocalPoint;
                        },
                        onScaleUpdate: (details) {
                          final shift =
                              (_lastFocal - details.localFocalPoint) *
                              (_source.width / constraints.maxWidth);
                          _lastFocal = details.localFocalPoint;
                          _update(_gestureZoom * details.scale, shift);
                        },
                        child: ClipOval(
                          child: CustomPaint(
                            painter: _CropPainter(widget.image, _source),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Drag to move and pinch to zoom.',
                textAlign: TextAlign.center,
              ),
              Semantics(
                label: 'Zoom',
                child: CupertinoSlider(
                  value: _zoom,
                  min: 1,
                  max: 5,
                  onChanged: _saving
                      ? null
                      : (value) => _update(value, Offset.zero),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (final (label, icon, direction) in [
                    (
                      'Move photo left',
                      CupertinoIcons.arrow_left,
                      const Offset(1, 0),
                    ),
                    (
                      'Move photo up',
                      CupertinoIcons.arrow_up,
                      const Offset(0, 1),
                    ),
                    (
                      'Move photo down',
                      CupertinoIcons.arrow_down,
                      const Offset(0, -1),
                    ),
                    (
                      'Move photo right',
                      CupertinoIcons.arrow_right,
                      const Offset(-1, 0),
                    ),
                  ])
                    Semantics(
                      label: label,
                      child: CupertinoButton(
                        onPressed: _saving
                            ? null
                            : () => _update(
                                _zoom,
                                direction * (_source.width / 12),
                              ),
                        child: Icon(icon),
                      ),
                    ),
                ],
              ),
              if (_error)
                const Text(
                  'Could not process the photo. Try again or choose another photo.',
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.image, this.source);

  final ui.Image image;
  final Rect source;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..color = CupertinoColors.white);
    canvas.drawImageRect(
      image,
      source,
      bounds,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_CropPainter oldDelegate) =>
      image != oldDelegate.image || source != oldDelegate.source;
}
