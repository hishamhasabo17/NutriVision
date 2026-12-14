
import 'package:flutter/foundation.dart';

class BarcodePlatformService {
  const BarcodePlatformService._();

  /// Returns whether camera-based barcode scanning
  /// is supported on the current platform.
  ///
  /// Manual barcode lookup remains available
  /// regardless of camera support.

  static bool get isCameraSupported {
    return supportsCamera(
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
    );
  }

  /// Pure platform check for deterministic unit tests.

  static bool supportsCamera({
    required bool isWeb,
    required TargetPlatform platform,
  }) {
    if (isWeb) {
      return true;
    }

    return switch (platform) {
      TargetPlatform.android => true,
      TargetPlatform.iOS => true,
      TargetPlatform.macOS => true,
      TargetPlatform.windows => false,
      TargetPlatform.linux => false,
      TargetPlatform.fuchsia => false,
    };
  }
}

