import 'package:flutter/material.dart';
import 'file_image_provider.dart';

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
    if (imageSource != null) {
      return Image(
        image: fileImageProvider(imageSource.path),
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

    return Container(
      width: width,
      height: height,
      color: Colors.grey[300],
    );
  }
}
