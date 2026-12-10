import 'dart:io';

import 'package:disalive/domain/models/upload_file.dart';
import 'package:flutter/widgets.dart';

ImageProvider uploadFileImageProvider(UploadFile file) =>
    file.hasNativePath ? FileImage(File(file.path)) : MemoryImage(file.bytes!);

class UploadFileImage extends StatelessWidget {
  const UploadFileImage(
    this.file, {
    super.key,
    this.fit,
    this.width,
    this.height,
    this.errorBuilder,
  });

  final UploadFile file;
  final BoxFit? fit;
  final double? width;
  final double? height;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  Widget build(BuildContext context) {
    if (!file.hasNativePath && file.bytes == null) {
      return errorBuilder?.call(
            context,
            StateError('Selected file has no readable data'),
            StackTrace.current,
          ) ??
          SizedBox(width: width, height: height);
    }

    return Image(
      image: uploadFileImageProvider(file),
      fit: fit,
      width: width,
      height: height,
      errorBuilder: errorBuilder,
    );
  }
}
