
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/error/error_handler.dart';

import 'package:nutrivision/features/food_analysis/domain/usecases/get_food_by_barcode_usecase.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/barcode_lookup_state.dart';

class BarcodeLookupCubit extends Cubit<BarcodeLookupState> {
  final GetFoodByBarcodeUseCase getFoodByBarcodeUseCase;

  int _requestId = 0;

  BarcodeLookupCubit({
    required this.getFoodByBarcodeUseCase,
  }) : super(const BarcodeLookupState());

  // --------------------------------------------------
  // Barcode normalization.
  //
  // Supports:
  // ASCII digits:          0123456789
  // Arabic-Indic digits:   ٠١٢٣٤٥٦٧٨٩
  // Persian digits:        ۰۱۲۳۴۵۶۷۸۹
  //
  // Leading zeros are preserved.
  // --------------------------------------------------

  static String normalizeBarcode(String barcode) {
    final normalized = StringBuffer();

    for (final codeUnit in barcode.trim().codeUnits) {
      if (codeUnit >= 0x0660 && codeUnit <= 0x0669) {
        normalized.writeCharCode(
          0x0030 + codeUnit - 0x0660,
        );
      } else if (
      codeUnit >= 0x06F0 &&
          codeUnit <= 0x06F9
      ) {
        normalized.writeCharCode(
          0x0030 + codeUnit - 0x06F0,
        );
      } else {
        normalized.writeCharCode(codeUnit);
      }
    }

    return normalized.toString();
  }

  // --------------------------------------------------
  // Product lookup.
  // --------------------------------------------------

  Future<void> lookupBarcode(String barcode) async {
    if (isClosed || state.isLoading) return;

    final normalizedBarcode = normalizeBarcode(
      barcode,
    );

    final currentRequestId = ++_requestId;

    if (!isValidBarcode(normalizedBarcode)) {
      emit(
        BarcodeLookupState(
          status: BarcodeLookupStatus.invalidBarcode,
          barcode: normalizedBarcode,
          errorMessage: 'Invalid product barcode.',
        ),
      );

      return;
    }

    emit(
      BarcodeLookupState(
        status: BarcodeLookupStatus.loading,
        barcode: normalizedBarcode,
      ),
    );

    try {
      final food = await getFoodByBarcodeUseCase(
        normalizedBarcode,
      );

      if (!_isCurrentRequest(currentRequestId)) {
        return;
      }

      if (food == null) {
        emit(
          BarcodeLookupState(
            status: BarcodeLookupStatus.notFound,
            barcode: normalizedBarcode,
            errorMessage: 'Product was not found.',
          ),
        );

        return;
      }

      emit(
        BarcodeLookupState(
          status: BarcodeLookupStatus.success,
          barcode: normalizedBarcode,
          food: food,
        ),
      );
    } on FormatException {
      if (!_isCurrentRequest(currentRequestId)) {
        return;
      }

      emit(
        BarcodeLookupState(
          status: BarcodeLookupStatus.unsupportedProduct,
          barcode: normalizedBarcode,
          errorMessage:
          'Product information is incomplete or unsupported.',
        ),
      );
    } on ErrorHandler catch (error) {
      if (!_isCurrentRequest(currentRequestId)) {
        return;
      }

      emit(
        BarcodeLookupState(
          status: BarcodeLookupStatus.failure,
          barcode: normalizedBarcode,
          errorMessage: error.failure.message,
        ),
      );
    } catch (_) {
      if (!_isCurrentRequest(currentRequestId)) {
        return;
      }

      emit(
        BarcodeLookupState(
          status: BarcodeLookupStatus.failure,
          barcode: normalizedBarcode,
          errorMessage:
          'Unable to load product. Please try again.',
        ),
      );
    }
  }

  // --------------------------------------------------
  // Retry previous lookup.
  // --------------------------------------------------

  Future<void> retry() async {
    if (isClosed || state.isLoading) return;

    final barcode = state.barcode;

    if (barcode.isEmpty) return;

    await lookupBarcode(barcode);
  }

  // --------------------------------------------------
  // Reset lookup state.
  // --------------------------------------------------

  void reset() {
    if (isClosed) return;

    _requestId++;

    emit(const BarcodeLookupState());
  }

  // --------------------------------------------------
  // GTIN validation.
  // --------------------------------------------------

  static bool isValidBarcode(String barcode) {
    final value = normalizeBarcode(barcode);

    const supportedLengths = {
      8,
      12,
      13,
      14,
    };

    if (!supportedLengths.contains(value.length) ||
        !RegExp(r'^[0-9]+$').hasMatch(value)) {
      return false;
    }

    // Reject placeholder barcodes containing
    // only zeros.

    if (RegExp(r'^0+$').hasMatch(value)) {
      return false;
    }

    // GTIN checksum validation.

    int sum = 0;
    int multiplier = 3;

    for (int i = value.length - 2; i >= 0; i--) {
      sum += int.parse(value[i]) * multiplier;

      multiplier = multiplier == 3 ? 1 : 3;
    }

    final expectedCheckDigit =
        (10 - (sum % 10)) % 10;

    final actualCheckDigit =
    int.parse(value[value.length - 1]);

    return expectedCheckDigit == actualCheckDigit;
  }

  // --------------------------------------------------
  // Request lifecycle.
  // --------------------------------------------------

  bool _isCurrentRequest(int requestId) {
    return !isClosed && requestId == _requestId;
  }

  @override
  Future<void> close() {
    _requestId++;

    return super.close();
  }
}
