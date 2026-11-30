import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:picture_resize/services/image_processor.dart';

Uint8List _createSamplePng({int width = 120, int height = 80}) {
  final image = img.Image(width: width, height: height, numChannels: 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      image.setPixelRgba(x, y, (x * 2) % 256, (y * 3) % 256, 128, 255);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  group('Filename helpers', () {
    test('stripFileExtension keeps dots inside filename', () {
      expect(stripFileExtension('urlaub.2026.foto.jpg'), 'urlaub.2026.foto');
      expect(stripFileExtension('bild.png'), 'bild');
      expect(stripFileExtension('ohne_endung'), 'ohne_endung');
      expect(stripFileExtension(null), 'image');
      expect(stripFileExtension('   '), 'image');
    });

    test('buildOutputFilename applies placeholders and fallback', () {
      expect(
        buildOutputFilename(
          originalFilename: 'my.photo.png',
          pattern: '[original]_web_[width]x[height]',
          width: 800,
          height: 600,
          extension: 'jpg',
        ),
        'my.photo_web_800x600.jpg',
      );

      expect(
        buildOutputFilename(
          originalFilename: 'photo.jpg',
          pattern: '   ',
          width: 400,
          height: 300,
          extension: 'png',
        ),
        'photo_web_400x300.png',
      );
    });
  });

  group('Proportional dimension helpers', () {
    test('calculates proportional height and width with min 1', () {
      expect(
        calculateProportionalHeight(
          width: 400,
          originalWidth: 800,
          originalHeight: 600,
        ),
        300,
      );
      expect(
        calculateProportionalWidth(
          height: 300,
          originalWidth: 800,
          originalHeight: 600,
        ),
        400,
      );
      expect(
        calculateProportionalHeight(
          width: 1,
          originalWidth: 10000,
          originalHeight: 10,
        ),
        1,
      );
    });
  });

  group('Watermark sanitization', () {
    test('replaces non-ASCII symbols for bitmap font compatibility', () {
      expect(
        sanitizeBitmapWatermark('© Robert Hofer – Größe'),
        '(c) Robert Hofer – Groesse',
      );
    });
  });

  group('Image processing', () {
    test('rejects zero or negative target dimensions', () {
      final pngBytes = _createSamplePng();
      final result = processImageBytes(
        ImageProcessRequest(
          bytes: pngBytes,
          width: 0,
          height: 50,
          format: 'jpg',
          quality: 85,
          interpolation: img.Interpolation.linear,
          stripMetadata: true,
          watermarkText: '',
          grayscale: false,
          adjustContrast: false,
        ),
      );
      expect(result, isNull);
    });

    test('resizes, applies filters & watermark even on tiny images', () {
      final pngBytes = _createSamplePng(width: 120, height: 80);
      final output = processImageBytes(
        ImageProcessRequest(
          bytes: pngBytes,
          width: 30,
          height: 20,
          format: 'jpg',
          quality: 80,
          interpolation: img.Interpolation.cubic,
          stripMetadata: true,
          watermarkText: '© Test',
          grayscale: true,
          adjustContrast: true,
          maxKb: 5,
        ),
      );
      expect(output, isNotNull);
      final decoded = img.decodeImage(output!);
      expect(decoded, isNotNull);
      expect(decoded!.width, 30);
      expect(decoded.height, 20);
    });

    test('rotates and flips image cleanly', () {
      final pngBytes = _createSamplePng(width: 100, height: 50);
      final rotated = transformImageBytes(
        ImageTransformRequest(
          bytes: pngBytes,
          action: ImageTransformAction.rotateRight,
        ),
      );
      expect(rotated, isNotNull);
      final decoded = img.decodeImage(rotated!);
      expect(decoded, isNotNull);
      expect(decoded!.width, 50);
      expect(decoded.height, 100);
    });
  });
}
