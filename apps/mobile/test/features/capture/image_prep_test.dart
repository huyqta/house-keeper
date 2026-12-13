import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/features/capture/data/image_prep.dart';
import 'package:image/image.dart' as img;

/// A JPEG like a phone camera makes: GPS + device in EXIF, rotated 90°.
Uint8List cameraJpeg({int width = 4000, int height = 3000}) {
  final image = img.Image(width: width, height: height)
    ..clear(img.ColorRgb8(200, 190, 170));
  // A dark block in the top-left corner to check rotation.
  img.fillRect(
    image,
    x1: 0,
    y1: 0,
    x2: 400,
    y2: 200,
    color: img.ColorRgb8(0, 0, 0),
  );
  image.exif
    ..imageIfd['Make'] = img.IfdValueAscii('PhoneMaker')
    ..imageIfd['Orientation'] =
        img.IfdValueShort(6) // rotate 90° CW
    ..gpsIfd['GPSLatitude'] = img.IfdValueRational(21, 1)
    ..gpsIfd['GPSLongitude'] = img.IfdValueRational(105, 1);
  return img.encodeJpg(image);
}

bool containsAscii(Uint8List bytes, String text) {
  final needle = text.codeUnits;
  outer:
  for (var i = 0; i <= bytes.length - needle.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (bytes[i + j] != needle[j]) continue outer;
    }
    return true;
  }
  return false;
}

void main() {
  late Uint8List input;
  setUpAll(() => input = cameraJpeg());

  test('the fixture really carries EXIF and GPS', () {
    expect(containsAscii(input, 'PhoneMaker'), isTrue);
    expect(img.decodeJpgExif(input)!.gpsIfd.isEmpty, isFalse);
  });

  test('strips all EXIF/GPS metadata', () {
    final out = prepareImage(input);
    expect(containsAscii(out.bytes, 'PhoneMaker'), isFalse);
    expect(containsAscii(out.bytes, 'Exif'), isFalse);
    final exif = img.decodeJpgExif(out.bytes);
    expect(exif == null || exif.isEmpty, isTrue);
  });

  test('applies EXIF rotation, then limits the long side to 2048 px', () {
    final out = prepareImage(input);
    // 4000×3000 rotated 90° → portrait 1536×2048.
    expect((out.width, out.height), (1536, 2048));
    final decoded = img.decodeJpg(out.bytes)!;
    expect((decoded.width, decoded.height), (1536, 2048));
    // The dark corner moved from top-left to top-right.
    expect(decoded.getPixel(1530, 5).r, lessThan(60));
    expect(decoded.getPixel(5, 5).r, greaterThan(150));
  });

  test('keeps small photos at their size', () {
    final out = prepareImage(cameraJpeg(width: 800, height: 600));
    expect(out.width * out.height, 800 * 600);
  });

  test('same photo → same SHA-256 (of the output bytes)', () {
    final a = prepareImage(input);
    final b = prepareImage(Uint8List.fromList(input));
    expect(a.sha256, b.sha256);
    expect(a.sha256, sha256.convert(a.bytes).toString());
    expect(a.mime, 'image/jpeg');
  });

  test('rejects data that is not an image', () {
    expect(
      () => prepareImage(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<ImagePrepException>()),
    );
  });

  test('also runs in a background isolate', () async {
    final out = await prepareImageInBackground(
      cameraJpeg(width: 640, height: 480),
    );
    expect(out.width, 480, reason: 'rotated');
  });
}
