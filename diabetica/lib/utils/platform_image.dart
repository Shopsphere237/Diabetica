import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:io';

class PlatformImage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    if (kIsWeb) {
      if (imageSource != null) {
        return Image.network(
          imageSource.path,
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              width: width,
              height: height,
              color: Colors.grey[300],
              child: const Icon(Icons.error, color: Colors.red),
            );
          },
        );
      }
    } else {
      if (imageSource != null) {
        return Image.file(
          imageSource is File ? imageSource : File(imageSource.path),
          fit: fit,
          width: width,
          height: height,
        );
      }
    }

    return Container(
      width: width,
      height: height,
      color: Colors.grey[300],
    );
  }
}
