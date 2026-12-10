
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/services/barcode_platform_service.dart';

void main() {
  group('Barcode Platform Support', () {
    test('supports camera scanning on Android', () {
      expect(
        BarcodePlatformService.supportsCamera(
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        isTrue,
      );
    });

    test('supports camera scanning on iOS', () {
      expect(
        BarcodePlatformService.supportsCamera(
          isWeb: false,
          platform: TargetPlatform.iOS,
        ),
        isTrue,
      );
    });

    test('supports camera scanning on macOS', () {
      expect(
        BarcodePlatformService.supportsCamera(
          isWeb: false,
          platform: TargetPlatform.macOS,
        ),
        isTrue,
      );
    });

    test('does not support camera scanning on Windows', () {
      expect(
        BarcodePlatformService.supportsCamera(
          isWeb: false,
          platform: TargetPlatform.windows,
        ),
        isFalse,
      );
    });

    test('does not support camera scanning on Linux', () {
      expect(
        BarcodePlatformService.supportsCamera(
          isWeb: false,
          platform: TargetPlatform.linux,
        ),
        isFalse,
      );
    });

    test('does not support camera scanning on Fuchsia', () {
      expect(
        BarcodePlatformService.supportsCamera(
          isWeb: false,
          platform: TargetPlatform.fuchsia,
        ),
        isFalse,
      );
    });
  });

  group('Barcode Web Platform Support', () {
    for (final platform in TargetPlatform.values) {
      test(
        'supports web scanning on ${platform.name}',
            () {
          expect(
            BarcodePlatformService.supportsCamera(
              isWeb: true,
              platform: platform,
            ),
            isTrue,
          );
        },
      );
    }
  });

  group('Current Platform Detection', () {
    test('current platform matches explicit platform check', () {
      expect(
        BarcodePlatformService.isCameraSupported,
        BarcodePlatformService.supportsCamera(
          isWeb: kIsWeb,
          platform: defaultTargetPlatform,
        ),
      );
    });
  });
}

