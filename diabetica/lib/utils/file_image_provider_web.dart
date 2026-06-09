import 'package:flutter/widgets.dart';

/// Web: image_picker returns a blob URL path; load it over the network.
ImageProvider fileImageProvider(String path) => NetworkImage(path);
