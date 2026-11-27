import 'dart:io';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ImageCompressor {
  /// Compresses [file] and returns the new (much smaller) file.
  /// [quality] is 0-100 (lower = smaller file, more artifacts).
  /// [maxWidth]/[maxHeight] downscale large photos before compressing.
  static Future<File> compress(
    File file, {
    int quality = 60,
    int maxWidth = 1280,
    int maxHeight = 1280,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final targetPath = p.join(
      tempDir.path,
      '${DateTime.now().millisecondsSinceEpoch}_compressed.jpg',
    );

    final result = await FlutterImageCompress.compressAndGetFile(
      file.absolute.path,
      targetPath,
      quality: quality,
      minWidth: maxWidth,
      minHeight: maxHeight,
      format: CompressFormat.jpeg,
    );

    if (result == null) {
      // Fall back to the original file if compression somehow fails,
      // rather than blocking the upload entirely.
      return file;
    }

    return File(result.path);
  }

  static double kilobytes(File file) => file.lengthSync() / 1024;
}