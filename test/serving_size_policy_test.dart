
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/serving_size_policy.dart';

void main() {
  group('Serving Size Policy', () {
    test('defines minimum serving amount', () {
      expect(ServingSizePolicy.minAmount, 10);
    });

    test('defines maximum serving amount', () {
      expect(ServingSizePolicy.maxAmount, 1500);
    });

    test('accepts minimum serving amount', () {
      expect(
        ServingSizePolicy.isValid(10),
        isTrue,
      );
    });

    test('accepts maximum serving amount', () {
      expect(
        ServingSizePolicy.isValid(1500),
        isTrue,
      );
    });

    test('accepts decimal serving amounts', () {
      expect(
        ServingSizePolicy.isValid(125.5),
        isTrue,
      );
    });

    test('rejects amounts below minimum', () {
      expect(
        ServingSizePolicy.isValid(9.99),
        isFalse,
      );
    });

    test('rejects amounts above maximum', () {
      expect(
        ServingSizePolicy.isValid(1500.01),
        isFalse,
      );
    });

    test('rejects zero amount', () {
      expect(
        ServingSizePolicy.isValid(0),
        isFalse,
      );
    });

    test('rejects negative amounts', () {
      expect(
        ServingSizePolicy.isValid(-100),
        isFalse,
      );
    });

    test('rejects NaN', () {
      expect(
        ServingSizePolicy.isValid(double.nan),
        isFalse,
      );
    });

    test('rejects infinite amounts', () {
      expect(
        ServingSizePolicy.isValid(double.infinity),
        isFalse,
      );

      expect(
        ServingSizePolicy.isValid(
          double.negativeInfinity,
        ),
        isFalse,
      );
    });
  });

  group('Serving Size Clamping', () {
    test('clamps amounts below minimum', () {
      expect(
        ServingSizePolicy.clamp(5),
        10,
      );
    });

    test('clamps amounts above maximum', () {
      expect(
        ServingSizePolicy.clamp(2000),
        1500,
      );
    });

    test('preserves valid decimal amounts', () {
      expect(
        ServingSizePolicy.clamp(125.75),
        125.75,
      );
    });

    test('rejects non-finite amounts', () {
      expect(
            () => ServingSizePolicy.clamp(double.nan),
        throwsArgumentError,
      );

      expect(
            () => ServingSizePolicy.clamp(
          double.infinity,
        ),
        throwsArgumentError,
      );
    });
  });

  group('Manual Serving Precision', () {
    test('accepts whole serving amounts', () {
      expect(
        ServingSizePolicy.hasValidPrecision(150),
        isTrue,
      );
    });

    test('accepts one decimal place', () {
      expect(
        ServingSizePolicy.hasValidPrecision(150.5),
        isTrue,
      );
    });

    test('accepts two decimal places', () {
      expect(
        ServingSizePolicy.hasValidPrecision(150.55),
        isTrue,
      );
    });

    test('rejects more than two decimal places', () {
      expect(
        ServingSizePolicy.hasValidPrecision(
          150.555,
        ),
        isFalse,
      );
    });

    test('handles floating point precision safely', () {
      expect(
        ServingSizePolicy.hasValidPrecision(10.12),
        isTrue,
      );
    });

    test('rejects non-finite precision values', () {
      expect(
        ServingSizePolicy.hasValidPrecision(
          double.nan,
        ),
        isFalse,
      );
    });

    test('accepts valid manual serving', () {
      expect(
        ServingSizePolicy.isValidManualServing(
          125.75,
        ),
        isTrue,
      );
    });

    test('rejects invalid manual serving range', () {
      expect(
        ServingSizePolicy.isValidManualServing(5),
        isFalse,
      );
    });

    test('rejects invalid manual serving precision', () {
      expect(
        ServingSizePolicy.isValidManualServing(
          125.755,
        ),
        isFalse,
      );
    });
  });
}

