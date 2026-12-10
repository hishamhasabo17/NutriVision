
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/food_repository.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/get_food_by_barcode_usecase.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/barcode_lookup_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/barcode_lookup_state.dart';

class FakeFoodRepository implements FoodRepository {
  int callCount = 0;

  String? lastBarcode;

  FoodItemEntity? result;

  Object? error;

  @override
  Future<FoodItemEntity?> getFoodByBarcode(
      String barcode,
      ) async {
    callCount++;

    lastBarcode = barcode;

    if (error != null) {
      throw error!;
    }

    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

void main() {
  const validBarcode = '3017620422003';

  const arabicBarcode = '٣٠١٧٦٢٠٤٢٢٠٠٣';

  const persianBarcode = '۳۰۱۷۶۲۰۴۲۲۰۰۳';

  const testFood = FoodItemEntity(
    id: 'off_3017620422003',
    name: 'Nutella',
    preparation: '',
    emoji: '🍫',
    category: 'Chocolate',
    servingLabel: '100g serving',
    defaultServingGrams: 100,
    caloriesPer100g: 539,
    proteinPer100g: 6.3,
    carbsPer100g: 57.5,
    fatPer100g: 30.9,
    source: FoodSource.openFoodFacts,
    barcode: validBarcode,
  );

  late FakeFoodRepository repository;

  late BarcodeLookupCubit cubit;

  setUp(() {
    repository = FakeFoodRepository();

    cubit = BarcodeLookupCubit(
      getFoodByBarcodeUseCase:
      GetFoodByBarcodeUseCase(repository),
    );
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  // --------------------------------------------------
  // Barcode normalization.
  // --------------------------------------------------

  group('Barcode Normalization', () {
    test('preserves ASCII digits', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode(
          validBarcode,
        ),
        validBarcode,
      );
    });

    test('normalizes Arabic-Indic digits', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode(
          arabicBarcode,
        ),
        validBarcode,
      );
    });

    test('normalizes Persian digits', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode(
          persianBarcode,
        ),
        validBarcode,
      );
    });

    test('normalizes all Arabic-Indic digits', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode(
          '٠١٢٣٤٥٦٧٨٩',
        ),
        '0123456789',
      );
    });

    test('normalizes all Persian digits', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode(
          '۰۱۲۳۴۵۶۷۸۹',
        ),
        '0123456789',
      );
    });

    test('supports mixed digit systems', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode(
          '0١۲3٤۵6٧۸9',
        ),
        '0123456789',
      );
    });

    test('trims surrounding whitespace', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode(
          '  $arabicBarcode  ',
        ),
        validBarcode,
      );
    });

    test('preserves leading zeros', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode(
          '٠٣٦٠٠٠٢٩١٤٥٢',
        ),
        '036000291452',
      );
    });

    test('returns empty string for empty input', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode(''),
        isEmpty,
      );
    });

    test('returns empty string for whitespace input', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode('   '),
        isEmpty,
      );
    });

    test('does not silently remove invalid characters', () {
      expect(
        BarcodeLookupCubit.normalizeBarcode(
          '١٢٣-ABC',
        ),
        '123-ABC',
      );
    });
  });

  // --------------------------------------------------
  // GTIN validation after normalization.
  // --------------------------------------------------

  group('Normalized Barcode Validation', () {
    test('accepts valid Arabic EAN-13 barcode', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          arabicBarcode,
        ),
        isTrue,
      );
    });

    test('accepts valid Persian EAN-13 barcode', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          persianBarcode,
        ),
        isTrue,
      );
    });

    test('accepts valid Arabic EAN-8 barcode', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '٩٦٣٨٥٠٧٤',
        ),
        isTrue,
      );
    });

    test('accepts valid Arabic UPC-A barcode', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '٠٣٦٠٠٠٢٩١٤٥٢',
        ),
        isTrue,
      );
    });

    test('accepts valid Arabic GTIN-14 barcode', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '١٠٠١٢٣٤٥٦٧٨٩٠٢',
        ),
        isTrue,
      );
    });

    test('accepts mixed digit systems', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '٣01762042200۳',
        ),
        isTrue,
      );
    });

    test('rejects incorrect Arabic checksum', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '٣٠١٧٦٢٠٤٢٢٠٠٤',
        ),
        isFalse,
      );
    });

    test('rejects incorrect Persian checksum', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '۳۰۱۷۶۲۰۴۲۲۰۰۴',
        ),
        isFalse,
      );
    });

    test('rejects unsupported barcode length', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '١٢٣٤٥',
        ),
        isFalse,
      );
    });

    test('rejects embedded whitespace', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '3017620 422003',
        ),
        isFalse,
      );
    });

    test('rejects embedded separators', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '3017620-422003',
        ),
        isFalse,
      );
    });

    test('rejects alphabetic characters', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '301762042200A',
        ),
        isFalse,
      );
    });

    test('rejects all-zero ASCII barcodes', () {
      const barcodes = [
        '00000000',
        '000000000000',
        '0000000000000',
        '00000000000000',
      ];

      for (final barcode in barcodes) {
        expect(
          BarcodeLookupCubit.isValidBarcode(barcode),
          isFalse,
          reason: 'Expected rejection for $barcode',
        );
      }
    });

    test('rejects all-zero Arabic barcodes', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '٠٠٠٠٠٠٠٠٠٠٠٠٠',
        ),
        isFalse,
      );
    });

    test('rejects all-zero Persian barcodes', () {
      expect(
        BarcodeLookupCubit.isValidBarcode(
          '۰۰۰۰۰۰۰۰۰۰۰۰۰',
        ),
        isFalse,
      );
    });
  });

  // --------------------------------------------------
  // Repository integration.
  // --------------------------------------------------

  group('Normalized Barcode Lookup', () {
    test('sends normalized Arabic barcode to repository',
            () async {
          repository.result = testFood;

          await cubit.lookupBarcode(arabicBarcode);

          expect(repository.callCount, 1);

          expect(
            repository.lastBarcode,
            validBarcode,
          );

          expect(
            cubit.state.status,
            BarcodeLookupStatus.success,
          );

          expect(
            cubit.state.barcode,
            validBarcode,
          );

          expect(
            cubit.state.food,
            same(testFood),
          );
        });

    test('sends normalized Persian barcode to repository',
            () async {
          repository.result = testFood;

          await cubit.lookupBarcode(persianBarcode);

          expect(repository.callCount, 1);

          expect(
            repository.lastBarcode,
            validBarcode,
          );

          expect(
            cubit.state.isSuccess,
            isTrue,
          );
        });

    test('normalizes mixed digits before lookup', () async {
      repository.result = testFood;

      await cubit.lookupBarcode(
        '٣01762042200۳',
      );

      expect(
        repository.lastBarcode,
        validBarcode,
      );

      expect(
        cubit.state.isSuccess,
        isTrue,
      );
    });

    test('preserves UPC-A leading zero during lookup',
            () async {
          await cubit.lookupBarcode(
            '٠٣٦٠٠٠٢٩١٤٥٢',
          );

          expect(repository.callCount, 1);

          expect(
            repository.lastBarcode,
            '036000291452',
          );
        });

    test('invalid Arabic barcode makes no API request',
            () async {
          await cubit.lookupBarcode(
            '٣٠١٧٦٢٠٤٢٢٠٠٤',
          );

          expect(repository.callCount, 0);

          expect(
            cubit.state.status,
            BarcodeLookupStatus.invalidBarcode,
          );
        });

    test('all-zero barcode makes no API request', () async {
      await cubit.lookupBarcode(
        '٠٠٠٠٠٠٠٠٠٠٠٠٠',
      );

      expect(repository.callCount, 0);

      expect(
        cubit.state.status,
        BarcodeLookupStatus.invalidBarcode,
      );
    });

    test('notFound state preserves normalized barcode',
            () async {
          repository.result = null;

          await cubit.lookupBarcode(arabicBarcode);

          expect(
            cubit.state.status,
            BarcodeLookupStatus.notFound,
          );

          expect(
            cubit.state.barcode,
            validBarcode,
          );

          expect(repository.callCount, 1);
        });

    test('retry reuses normalized barcode', () async {
      repository.error = Exception(
        'Temporary network failure',
      );

      await cubit.lookupBarcode(arabicBarcode);

      expect(
        cubit.state.status,
        BarcodeLookupStatus.failure,
      );

      expect(
        cubit.state.barcode,
        validBarcode,
      );

      repository.error = null;

      repository.result = testFood;

      await cubit.retry();

      expect(repository.callCount, 2);

      expect(
        repository.lastBarcode,
        validBarcode,
      );

      expect(
        cubit.state.isSuccess,
        isTrue,
      );
    });

    test('unsupported product preserves normalized barcode',
            () async {
          repository.error = const FormatException(
            'Missing nutrition data',
          );

          await cubit.lookupBarcode(persianBarcode);

          expect(
            cubit.state.status,
            BarcodeLookupStatus.unsupportedProduct,
          );

          expect(
            cubit.state.barcode,
            validBarcode,
          );
        });

    test('reset clears normalized barcode', () async {
      repository.result = testFood;

      await cubit.lookupBarcode(arabicBarcode);

      expect(
        cubit.state.isSuccess,
        isTrue,
      );

      cubit.reset();

      expect(
        cubit.state.status,
        BarcodeLookupStatus.initial,
      );

      expect(cubit.state.barcode, isEmpty);

      expect(cubit.state.food, isNull);
    });
  });
}
