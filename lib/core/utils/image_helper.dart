import 'dart:convert';
import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class PreparedMealImage {
  const PreparedMealImage({
    required this.localPath,
    required this.base64Jpeg,
    required this.compressedBytesLength,
  });

  final String localPath;
  final String base64Jpeg;
  final int compressedBytesLength;
}

class ImageHelper {
  const ImageHelper._();

  static const _uuid = Uuid();

  /// Saves a compact local copy and returns compressed JPEG base64 for AI.
  /// Food photos use 768px @ Q70 (~60–110 KB); nutrition labels use 1024px @ Q80 for crisp small text.
  static Future<PreparedMealImage> prepareForAnalysis(
    String sourcePath, {
    bool highDetailForText = false,
  }) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(docsDir.path, 'meal_photos'));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }

    final targetPath = p.join(photosDir.path, '${_uuid.v4()}.jpg');
    final maxDim = highDetailForText ? 1024 : 768;
    final quality = highDetailForText ? 80 : 70;
    final compressed = await FlutterImageCompress.compressWithFile(
      sourcePath,
      minWidth: maxDim,
      minHeight: maxDim,
      quality: quality,
      format: CompressFormat.jpeg,
    );

    final bytes = compressed ?? await File(sourcePath).readAsBytes();
    await File(targetPath).writeAsBytes(bytes, flush: true);

    return PreparedMealImage(
      localPath: targetPath,
      base64Jpeg: base64Encode(bytes),
      compressedBytesLength: bytes.length,
    );
  }
}
