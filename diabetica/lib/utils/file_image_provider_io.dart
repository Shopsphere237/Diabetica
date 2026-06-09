import 'dart:io';
import 'package:flutter/widgets.dart';

/// Native: render a picked image straight from the local file.
ImageProvider fileImageProvider(String path) => FileImage(File(path));
