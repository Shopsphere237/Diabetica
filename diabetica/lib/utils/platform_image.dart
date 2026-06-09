import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart' show XFile;
import 'file_image_provider.dart';

/// Renders an image from an [XFile] (or any object exposing `.path`).
///
/// Flutter's built-in decoder can't display TIFF, so .tif/.tiff sources are
/// decoded with the `image` package and re-encoded to PNG for [Image.memory].
/// Everything else takes the normal file/network path.
class PlatformImage extends StatefulWidget {
  final dynamic imageSource;
  final BoxFit fit;
  final double? width;
  final double? height;

  const PlatformImage({
    super.key,
    required this.imageSource,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  @override
  State<PlatformImage> createState() => _PlatformImageState();
}

class _PlatformImageState extends State<PlatformImage> {
  Future<Uint8List?>? _tifPng;

  bool get _isTif {
    final src = widget.imageSource;
    if (src == null) return false;
    final name = (src is XFile ? src.name : src.path).toString().toLowerCase();
    return name.endsWith('.tif') || name.endsWith('.tiff');
  }

  @override
  void initState() {
    super.initState();
    if (_isTif) _tifPng = _decodeTif();
  }

  @override
  void didUpdateWidget(PlatformImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageSource != widget.imageSource) {
      _tifPng = _isTif ? _decodeTif() : null;
    }
  }

  Future<Uint8List?> _decodeTif() async {
    try {
      final bytes = await (widget.imageSource as XFile).readAsBytes();
      final decoded = img.decodeImage(bytes); // auto-detects TIFF
      if (decoded == null) return null;
      return img.encodePng(decoded);
    } catch (_) {
      return null;
    }
  }

  Widget _box([Widget? child]) => Container(
        width: widget.width,
        height: widget.height,
        color: Colors.grey[300],
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    if (widget.imageSource == null) return _box();

    if (_isTif) {
      return FutureBuilder<Uint8List?>(
        future: _tifPng,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return _box(const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            ));
          }
          if (snap.data == null) {
            return _box(const Icon(Icons.error, color: Colors.red));
          }
          return Image.memory(
            snap.data!,
            fit: widget.fit,
            width: widget.width,
            height: widget.height,
          );
        },
      );
    }

    return Image(
      image: fileImageProvider(widget.imageSource.path),
      fit: widget.fit,
      width: widget.width,
      height: widget.height,
      errorBuilder: (context, error, stackTrace) =>
          _box(const Icon(Icons.error, color: Colors.red)),
    );
  }
}
