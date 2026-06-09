// Returns an [ImageProvider] for a locally picked image path.
//
// Native (dart:io) wraps the path in a File; web has no File, so the picked
// XFile path is a blob URL served via NetworkImage. The conditional export
// keeps `dart:io` out of the web compile entirely.
export 'file_image_provider_io.dart'
    if (dart.library.html) 'file_image_provider_web.dart';
