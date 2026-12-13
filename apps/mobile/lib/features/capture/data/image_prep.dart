import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:meta/meta.dart';

/// A photo ready to store and send to AI (AI_GUIDE "Chuẩn bị ảnh").
@immutable
class PreparedImage {
  const new({
    required this.bytes,
    required this.sha256,
    required this.width,
    required this.height,
  });

  /// JPEG without any EXIF/GPS metadata.
  final Uint8List bytes;

  /// Hex SHA-256 of [bytes]: the same photo always gives the same hash.
  final String sha256;
  final int width;
  final int height;

  String get mime => 'image/jpeg';
}

class ImagePrepException implements Exception {
  const new(this.message);

  final String message;

  @override
  String toString() => 'ImagePrepException: $message';
}

const maxImageSide = 2048;
const jpegQuality = 85;

/// Rotates by EXIF → drops all metadata → long side ≤ [maxImageSide] →
/// JPEG q[jpegQuality] → SHA-256. Pure function; see
/// [prepareImageInBackground].
PreparedImage prepareImage(Uint8List input) {
  final decoded = img.decodeImage(input);
  if (decoded == null) throw const ImagePrepException('unsupported image');

  // Apply the camera's rotation to the pixels, then forget all metadata
  // (location, device, time) before anything leaves the phone (rule 9).
  var image = img.bakeOrientation(decoded)..exif = img.ExifData();
  final longSide = image.width > image.height ? image.width : image.height;
  if (longSide > maxImageSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: maxImageSide)
        : img.copyResize(image, height: maxImageSide);
    image.exif = img.ExifData();
  }
  final bytes = img.encodeJpg(image, quality: jpegQuality);
  return PreparedImage(
    bytes: bytes,
    sha256: sha256.convert(bytes).toString(),
    width: image.width,
    height: image.height,
  );
}

/// Runs [prepareImage] off the UI thread.
Future<PreparedImage> prepareImageInBackground(Uint8List input) =>
    Isolate.run(() => prepareImage(input));
