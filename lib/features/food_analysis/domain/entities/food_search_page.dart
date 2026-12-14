
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

/// Opaque pagination cursor.
///
/// Its implementation belongs to the data layer.
abstract class FoodSearchCursor {
  const FoodSearchCursor();
}

/// Represents all matching results loaded so far.
class FoodSearchPage {
  final List<FoodItemEntity> results;

  final FoodSearchCursor? nextCursor;

  FoodSearchPage({
    required List<FoodItemEntity> results,
    this.nextCursor,
  }) : results = List<FoodItemEntity>.unmodifiable(
    results,
  );

  bool get hasMore => nextCursor != null;

  bool get isEmpty => results.isEmpty;

  bool get isNotEmpty => results.isNotEmpty;
}

/// Domain-level cancellation.
///
/// Does not depend on Dio or any HTTP client.
class FoodSearchCancellation {
  bool _isCancelled = false;

  final List<void Function()> _listeners = [];

  bool get isCancelled => _isCancelled;

  void throwIfCancelled() {
    if (_isCancelled) {
      throw const FoodSearchCancelledException();
    }
  }

  void Function() addListener(
      void Function() listener,
      ) {
    if (_isCancelled) {
      listener();

      return () {};
    }

    _listeners.add(listener);

    return () {
      _listeners.remove(listener);
    };
  }

  void cancel() {
    if (_isCancelled) {
      return;
    }

    _isCancelled = true;

    final listeners =
    List<void Function()>.from(
      _listeners,
    );

    _listeners.clear();

    for (final listener in listeners) {
      listener();
    }
  }
}

class FoodSearchCancelledException
    implements Exception {
  const FoodSearchCancelledException();

  @override
  String toString() {
    return 'Food search was cancelled.';
  }
}
