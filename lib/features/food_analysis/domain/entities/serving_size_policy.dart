
class ServingSizePolicy {
  const ServingSizePolicy._();

  static const double minAmount = 10.0;

  static const double maxAmount = 1500.0;

  static const int maxDecimalPlaces = 2;

  static const int sliderDivisions = 149;

  static bool isValid(double amount) {
    return amount.isFinite &&
        amount >= minAmount &&
        amount <= maxAmount;
  }

  static double clamp(double amount) {
    if (!amount.isFinite) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Serving amount must be finite.',
      );
    }

    return amount
        .clamp(minAmount, maxAmount)
        .toDouble();
  }

  static bool hasValidPrecision(double amount) {
    if (!amount.isFinite) {
      return false;
    }

    final scaled = amount * 100;

    if (!scaled.isFinite) {
      return false;
    }

    return (scaled - scaled.roundToDouble()).abs()
        < 0.000001;
  }

  static bool isValidManualServing(double amount) {
    return isValid(amount) &&
        hasValidPrecision(amount);
  }
}
