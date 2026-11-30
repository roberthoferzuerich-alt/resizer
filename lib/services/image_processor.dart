import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Supported image transform operations.
enum ImageTransformAction {
  rotateLeft,
  rotateRight,
  flipHorizontal,
  flipVertical,
}

/// Request payload for background image processing (safe to pass to `compute`).
class ImageProcessRequest {
  const ImageProcessRequest({
    required this.bytes,
    required this.width,
    required this.height,
    required this.format,
    required this.quality,
    required this.interpolation,
    required this.stripMetadata,
    required this.watermarkText,
    required this.grayscale,
    required this.adjustContrast,
    this.maxKb,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final String format;
  final int quality;
  final img.Interpolation interpolation;
  final bool stripMetadata;
  final String watermarkText;
  final bool grayscale;
  final bool adjustContrast;
  final int? maxKb;
}

/// Request payload for lossless image transformation (rotate / flip).
class ImageTransformRequest {
  const ImageTransformRequest({
    required this.bytes,
    required this.action,
  });

  final Uint8List bytes;
  final ImageTransformAction action;
}

/// Removes only the last file extension from [filename].
///
/// Example: `'my.photo.2026.jpg'` -> `'my.photo.2026'`.
String stripFileExtension(String? filename) {
  if (filename == null || filename.trim().isEmpty) return 'image';
  final trimmed = filename.trim();
  final lastDot = trimmed.lastIndexOf('.');
  if (lastDot <= 0) return trimmed;
  return trimmed.substring(0, lastDot);
}

/// Builds a safe output filename from [pattern], dimensions, and [extension].
String buildOutputFilename({
  required String? originalFilename,
  required String pattern,
  required int width,
  required int height,
  required String extension,
}) {
  final ext = extension.toLowerCase();
  final baseName = stripFileExtension(originalFilename);
  final effectivePattern =
      pattern.trim().isEmpty ? '[original]_web_[width]x[height]' : pattern.trim();

  var newName = effectivePattern
      .replaceAll('[original]', baseName)
      .replaceAll('[width]', width.toString())
      .replaceAll('[height]', height.toString())
      .replaceAll('[ext]', ext)
      .trim();

  if (newName.isEmpty || newName == '.$ext') {
    newName = '${baseName}_web_${width}x$height';
  }
  if (!newName.toLowerCase().endsWith('.$ext')) {
    newName = '$newName.$ext';
  }
  return newName;
}

/// Calculates proportional height for a target [width], clamped to at least 1.
int calculateProportionalHeight({
  required int width,
  required int originalWidth,
  required int originalHeight,
}) {
  if (width <= 0 || originalWidth <= 0 || originalHeight <= 0) return 1;
  final ratio = originalHeight / originalWidth;
  return math.max(1, (width * ratio).round());
}

/// Calculates proportional width for a target [height], clamped to at least 1.
int calculateProportionalWidth({
  required int height,
  required int originalWidth,
  required int originalHeight,
}) {
  if (height <= 0 || originalWidth <= 0 || originalHeight <= 0) return 1;
  final ratio = originalWidth / originalHeight;
  return math.max(1, (height * ratio).round());
}

/// Replaces common non-ASCII characters unsupported by `img.arial24`
/// with readable ASCII equivalents so watermarks never drop characters.
String sanitizeBitmapWatermark(String text) {
  return text
      .replaceAll('©', '(c)')
      .replaceAll('®', '(R)')
      .replaceAll('™', '(TM)')
      .replaceAll('ä', 'ae')
      .replaceAll('ö', 'oe')
      .replaceAll('ü', 'ue')
      .replaceAll('Ä', 'Ae')
      .replaceAll('Ö', 'Oe')
      .replaceAll('Ü', 'Ue')
      .replaceAll('ß', 'ss');
}

/// Top-level function for `compute`: rotates or flips an image losslessly (PNG).
Uint8List? transformImageBytes(ImageTransformRequest request) {
  img.Image? image = img.decodeImage(request.bytes);
  if (image == null) return null;

  switch (request.action) {
    case ImageTransformAction.rotateLeft:
      image = img.copyRotate(image, angle: -90);
    case ImageTransformAction.rotateRight:
      image = img.copyRotate(image, angle: 90);
    case ImageTransformAction.flipHorizontal:
      image = img.flipHorizontal(image);
    case ImageTransformAction.flipVertical:
      image = img.flipVertical(image);
  }

  return Uint8List.fromList(img.encodePng(image));
}

/// Top-level function for `compute`: decodes, resizes, filters, watermarks,
/// and encodes an image to JPG or PNG.
Uint8List? processImageBytes(ImageProcessRequest request) {
  if (request.width <= 0 || request.height <= 0) return null;

  img.Image? processed = img.decodeImage(request.bytes);
  if (processed == null) return null;

  // Metadata
  if (request.stripMetadata) {
    processed.exif.clear();
  }

  // Resize image
  processed = img.copyResize(
    processed,
    width: request.width,
    height: request.height,
    interpolation: request.interpolation,
  );

  // Filters
  if (request.grayscale) {
    processed = img.grayscale(processed);
  }

  if (request.adjustContrast) {
    processed = img.adjustColor(processed, contrast: 1.2);
  }

  // Watermark (clamped coordinates + subtle shadow for contrast on bright areas)
  final watermark = sanitizeBitmapWatermark(request.watermarkText.trim());
  if (watermark.isNotEmpty) {
    final x = math.min(20, math.max(2, processed.width - 10));
    final y = math.max(4, processed.height - 40);
    img.drawString(
      processed,
      watermark,
      font: img.arial24,
      x: x + 1,
      y: y + 1,
      color: img.ColorRgb8(0, 0, 0),
    );
    img.drawString(
      processed,
      watermark,
      font: img.arial24,
      x: x,
      y: y,
      color: img.ColorRgb8(255, 255, 255),
    );
  }

  // Encode
  if (request.format == 'jpg') {
    // Flatten transparency onto a white background when exporting to JPEG.
    if (processed.hasAlpha) {
      final background = img.Image(
        width: processed.width,
        height: processed.height,
      )..clear(img.ColorRgb8(255, 255, 255));
      processed = img.compositeImage(background, processed);
    }

    final initialQuality = request.quality.clamp(10, 100);
    var outputBytes = Uint8List.fromList(
      img.encodeJpg(processed, quality: initialQuality),
    );

    // Target File Size Logic using binary search (faster than -5 step loop)
    final maxKb = request.maxKb;
    if (maxKb != null && maxKb > 0) {
      final maxBytes = maxKb * 1024;
      if (outputBytes.lengthInBytes > maxBytes) {
        var low = 10;
        var high = initialQuality - 1;
        Uint8List? bestFit;

        while (low <= high) {
          final mid = (low + high) ~/ 2;
          final candidate = Uint8List.fromList(
            img.encodeJpg(processed, quality: mid),
          );
          if (candidate.lengthInBytes <= maxBytes) {
            bestFit = candidate;
            low = mid + 1;
          } else {
            high = mid - 1;
          }
        }

        if (bestFit != null) {
          outputBytes = bestFit;
        } else {
          outputBytes = Uint8List.fromList(
            img.encodeJpg(processed, quality: 10),
          );
        }
      }
    }
    return outputBytes;
  }

  return Uint8List.fromList(img.encodePng(processed));
}
