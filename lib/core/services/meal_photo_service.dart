

import 'dart:typed_data';
import 'dart:ui' as ui;

class MealPhotoService {
  const MealPhotoService._();

  static const int maxBytes = 40 * 1024;

  static Future<Uint8List> compress(
      Uint8List source,
      ) async {
    if (source.isEmpty ||
        source.lengthInBytes > 5 * 1024 * 1024) {
      throw ArgumentError('Invalid meal photo.');
    }

    const sizes = [512, 384, 256, 192, 128, 96, 64];

    for (final size in sizes) {
      final codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromUint8List(source),
        getTargetSize: (width, height) {
          final longest = width > height ? width : height;

          final scale =
          longest > size ? size / longest : 1.0;

          return ui.TargetImageSize(
            width: (width * scale).round().clamp(1, size).toInt(),
            height: (height * scale).round().clamp(1, size).toInt(),
          );
        },
      );

      try {
        final frame = await codec.getNextFrame();

        try {
          final data = await frame.image.toByteData(
            format: ui.ImageByteFormat.png,
          );

          if (data != null &&
              data.lengthInBytes <= maxBytes) {
            return Uint8List.fromList(
              data.buffer.asUint8List(
                data.offsetInBytes,
                data.lengthInBytes,
              ),
            );
          }
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    }

    throw StateError('Unable to compress meal photo.');
  }
}
