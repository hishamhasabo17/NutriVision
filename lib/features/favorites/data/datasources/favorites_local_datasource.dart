
import 'dart:async';
import 'dart:convert';

import 'package:nutrivision/features/favorites/data/models/favorite_item_model.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FavoritesLocalDataSource {
  static const String _storageKey =
      'nutrivision_favorites_v1';

  final SharedPreferences preferences;

  final StreamController<List<FavoriteItemEntity>>
  _controller =
  StreamController<List<FavoriteItemEntity>>.broadcast();

  // ==========================================================
  // Local storage lifecycle.
  // ==========================================================

  List<FavoriteItemModel>? _cache;

  bool _disposed = false;

  Future<void>? _disposeFuture;

  // ==========================================================
  // Persistence confirmation.
  //
  // SharedPreferences may update its internal cache before
  // a platform write is confirmed.
  //
  // After a failed write, require a successful reload
  // before accepting another read or mutation.
  // ==========================================================

  bool _requiresStorageReload = false;

  bool _storageStatusUnconfirmed = false;

  // ==========================================================
  // Serialized operation queue.
  // ==========================================================

  Future<void>? _operationQueue;

  FavoritesLocalDataSource({
    required this.preferences,
  });

  // ==========================================================
  // Original default demo favorites.
  // ==========================================================

  static const List<FavoriteItemModel> _defaultSeed = [
    FavoriteItemModel(
      id: 'food_chicken_breast',
      type: FavoriteType.food,
      title: 'Chicken Breast',
      subtitle: '165 kcal · 31g protein',
      emoji: '🍗',
      calories: 165,
      proteinGrams: 31,
    ),
    FavoriteItemModel(
      id: 'food_protein_oatmeal',
      type: FavoriteType.food,
      title: 'Protein Oatmeal',
      subtitle: '420 kcal · 32g protein',
      emoji: '🥣',
      calories: 420,
      proteinGrams: 32,
    ),
    FavoriteItemModel(
      id: 'food_tuna_water',
      type: FavoriteType.food,
      title: 'Tuna in Water',
      subtitle: '116 kcal · 26g protein',
      emoji: '🐟',
      calories: 116,
      proteinGrams: 26,
    ),
    FavoriteItemModel(
      id: 'food_boiled_egg',
      type: FavoriteType.food,
      title: 'Boiled Egg',
      subtitle: '78 kcal · 6g protein',
      emoji: '🍳',
      calories: 78,
      proteinGrams: 6,
    ),
    FavoriteItemModel(
      id: 'meal_grilled_chicken_bowl',
      type: FavoriteType.meal,
      title: 'Grilled Chicken Bowl',
      subtitle: '570 kcal · 68g protein',
      emoji: '🍗',
      calories: 570,
      proteinGrams: 68,
    ),
  ];

  // ==========================================================
  // Lifecycle validation.
  // ==========================================================

  void _ensureAvailable() {
    if (_disposed) {
      throw StateError(
        'Favorites local data source is disposed.',
      );
    }
  }

  // ==========================================================
  // Execute operations sequentially.
  //
  // A failed operation must not permanently block
  // subsequent operations in the queue.
  // ==========================================================


  Future<T> _runSerialized<T>(
      Future<T> Function() operation,
      ) {
    if (_disposed) {
      return Future<T>.error(
        StateError(
          'Favorites local data source is disposed.',
        ),
      );
    }

    final previousOperation = _operationQueue;

    Future<T> execute() async {
      _ensureAvailable();

      return await operation();
    }

    final result = previousOperation == null
        ? Future<T>.microtask(execute)
        : previousOperation.then<T>(
          (_) => execute(),
    );

    late final Future<void> queueTail;

    void clearCompletedQueue() {
      if (identical(_operationQueue, queueTail)) {
        _operationQueue = null;
      }
    }

    queueTail = result.then<void>(
          (_) {
        clearCompletedQueue();
      },
      onError: (
          Object error,
          StackTrace stackTrace,
          ) {
        clearCompletedQueue();

        // Keep the queue available after failures.
        // The original caller receives the error
        // through the result Future.
      },
    );

    _operationQueue = queueTail;

    return result;
  }


  // ==========================================================
  // Favorite identity validation.
  // ==========================================================

  static bool _isValidIdentity(String id) {
    return id.trim().isNotEmpty &&
        id == id.trim();
  }

  static void _validateIdentity(String id) {
    if (!_isValidIdentity(id)) {
      throw ArgumentError(
        'Invalid favorite identity.',
      );
    }
  }

  // ==========================================================
  // Favorite content validation.
  // ==========================================================

  static void _validateFavorite(
      FavoriteItemEntity item,
      ) {
    _validateIdentity(item.id);

    if (item.title.trim().isEmpty) {
      throw const FormatException(
        'Invalid favorite title.',
      );
    }
  }

  // ==========================================================
  // Create a detached model snapshot.
  // ==========================================================

  static FavoriteItemModel _snapshotFavorite(
      FavoriteItemEntity item,
      ) {
    _validateFavorite(item);

    final model =
    FavoriteItemModel.fromEntity(item);

    final encoded =
    jsonEncode(model.toJson());

    final decoded = jsonDecode(encoded);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid favorite snapshot.',
      );
    }

    final snapshot =
    FavoriteItemModel.fromJson(decoded);

    _validateFavorite(snapshot);

    if (snapshot.id != item.id ||
        snapshot.type != item.type) {
      throw const FormatException(
        'Favorite snapshot identity changed.',
      );
    }

    return snapshot;
  }

  // ==========================================================
  // Return detached and immutable favorite lists.
  // ==========================================================

  static List<FavoriteItemEntity> _snapshotItems(
      Iterable<FavoriteItemEntity> items,
      ) {
    return List<FavoriteItemEntity>.unmodifiable(
      items.map(_snapshotFavorite),
    );
  }

  // ==========================================================
  // Validate complete favorite collections.
  //
  // Identity consists of both FavoriteType and ID.
  // ==========================================================

  static void _validateCollection(
      Iterable<FavoriteItemModel> items,
      ) {
    final identities = <FavoriteType, Set<String>>{};

    for (final item in items) {
      _validateFavorite(item);

      final ids = identities.putIfAbsent(
        item.type,
            () => <String>{},
      );

      if (!ids.add(item.id)) {
        throw const FormatException(
          'Duplicate favorite identity.',
        );
      }
    }
  }

  // ==========================================================
  // Report an uncertain storage result.
  //
  // Never expose a failed persistence result as a
  // successfully committed collection.
  // ==========================================================

  void _markStorageUnconfirmed(
      StackTrace stackTrace,
      ) {
    _cache = null;

    _requiresStorageReload = true;

    if (_storageStatusUnconfirmed) {
      return;
    }

    _storageStatusUnconfirmed = true;

    if (!_disposed && !_controller.isClosed) {
      _controller.addError(
        StateError(
          'Could not verify local favorites storage.',
        ),
        stackTrace,
      );
    }
  }

  // ==========================================================
  // Reload platform storage after an uncertain write.
  //
  // Never accept potentially outdated SharedPreferences
  // cache values if the reload itself fails.
  // ==========================================================

  Future<void> _reloadStorageIfRequired() async {
    _ensureAvailable();

    if (!_requiresStorageReload) {
      return;
    }

    try {
      await preferences.reload();

      _ensureAvailable();

      _requiresStorageReload = false;
    } catch (error, stackTrace) {
      _markStorageUnconfirmed(stackTrace);

      Error.throwWithStackTrace(
        error,
        stackTrace,
      );
    }
  }

  // ==========================================================
  // Accept a successfully loaded or persisted collection.
  //
  // Publish a recovery event after an uncertain storage
  // period so active observers can restore their state.
  // ==========================================================

  void _acceptConfirmedItems(
      List<FavoriteItemModel> items, {
        bool publishChange = false,
      }) {
    _ensureAvailable();

    _validateCollection(items);

    final confirmed =
    List<FavoriteItemModel>.unmodifiable([
      for (final item in items)
        _snapshotFavorite(item),
    ]);

    final shouldPublish =
        publishChange || _storageStatusUnconfirmed;

    final notification = shouldPublish
        ? _snapshotItems(confirmed)
        : null;

    _cache = confirmed;

    _requiresStorageReload = false;

    _storageStatusUnconfirmed = false;

    if (notification != null &&
        !_controller.isClosed) {
      _controller.add(notification);
    }
  }

  // ==========================================================
  // Load persisted favorites or initialize demo data.
  //
  // This method must only run inside the serialized queue.
  // ==========================================================

  Future<List<FavoriteItemModel>> _loadOrSeed() async {
    _ensureAvailable();

    // A failed platform reload must block both reads
    // and subsequent mutations.

    await _reloadStorageIfRequired();

    _ensureAvailable();

    final cached = _cache;

    if (cached != null) {
      return List<FavoriteItemModel>.from(cached);
    }

    try {
      final raw = preferences.getString(
        _storageKey,
      );

      // ======================================================
      // Initialize default demo data only when no stored
      // collection exists.
      // ======================================================

      if (raw == null) {
        final seed = <FavoriteItemModel>[
          for (final item in _defaultSeed)
            _snapshotFavorite(item),
        ];

        _validateCollection(seed);

        await _persist(seed);

        _ensureAvailable();

        _acceptConfirmedItems(seed);

        return List<FavoriteItemModel>.from(
          _cache!,
        );
      }

      // ======================================================
      // Parse the complete stored collection.
      //
      // Never overwrite corrupted data with defaults.
      // ======================================================

      final decoded = jsonDecode(raw);

      if (decoded is! List<dynamic>) {
        throw const FormatException(
          'Invalid stored favorites collection.',
        );
      }

      final items = <FavoriteItemModel>[];

      for (final entry in decoded) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException(
            'Invalid stored favorite entry.',
          );
        }

        final item =
        FavoriteItemModel.fromJson(entry);

        items.add(
          _snapshotFavorite(item),
        );
      }

      _validateCollection(items);

      _acceptConfirmedItems(items);

      return List<FavoriteItemModel>.from(
        _cache!,
      );
    } catch (error, stackTrace) {
      // Never retain an apparently confirmed collection
      // after a failed or malformed storage read.

      _markStorageUnconfirmed(stackTrace);

      Error.throwWithStackTrace(
        error,
        stackTrace,
      );
    }
  }

  // ==========================================================
  // Persist a complete favorite collection.
  //
  // Never silently accept an unsuccessful write.
  // Never automatically repeat a failed mutation.
  // ==========================================================

  Future<void> _persist(
      List<FavoriteItemModel> items,
      ) async {
    _ensureAvailable();

    _validateCollection(items);

    final encoded = jsonEncode(
      items.map(
            (item) => item.toJson(),
      ).toList(),
    );

    try {
      final succeeded = await preferences.setString(
        _storageKey,
        encoded,
      );

      if (!succeeded) {
        throw StateError(
          'Could not confirm local favorites persistence.',
        );
      }
    } catch (error, stackTrace) {
      // ======================================================
      // SharedPreferences may have modified its internal
      // cache even though persistence failed.
      //
      // Discard our cache and require a successful platform
      // reload before any subsequent operation.
      // ======================================================

      _markStorageUnconfirmed(stackTrace);

      // Preserve the original persistence failure.
      //
      // Recovery is performed by the next explicit read
      // or mutation, not by repeating this write.

      Error.throwWithStackTrace(
        error,
        stackTrace,
      );
    }
  }

  // ==========================================================
  // Commit successfully persisted changes.
  //
  // Update cache and observers only after the underlying
  // persistence operation reports success.
  // ==========================================================

  Future<void> _commit(
      List<FavoriteItemModel> items,
      ) async {
    _ensureAvailable();

    final pending =
    List<FavoriteItemModel>.unmodifiable([
      for (final item in items)
        _snapshotFavorite(item),
    ]);

    _validateCollection(pending);

    await _persist(pending);

    _ensureAvailable();

    try {
      _acceptConfirmedItems(
        pending,
        publishChange: true,
      );
    } catch (error, stackTrace) {
      // Persistence may have succeeded even if publishing
      // the resulting snapshot failed.

      _markStorageUnconfirmed(stackTrace);

      Error.throwWithStackTrace(
        error,
        stackTrace,
      );
    }
  }

  // ==========================================================
  // Watch committed favorite changes.
  //
  // Preserve the existing broadcast stream contract.
  //
  // Initial state is loaded through getFavorites()
  // or isFavorite().
  // ==========================================================

  Stream<List<FavoriteItemEntity>> watchFavorites() {
    if (_disposed) {
      return Stream<List<FavoriteItemEntity>>.error(
        StateError(
          'Favorites local data source is disposed.',
        ),
      );
    }

    return _controller.stream;
  }

  // ==========================================================
  // Retrieve the current favorite collection.
  // ==========================================================

  Future<List<FavoriteItemEntity>> getFavorites() {
    return _runSerialized<List<FavoriteItemEntity>>(
          () async {
        final items = await _loadOrSeed();

        _ensureAvailable();

        return _snapshotItems(items);
      },
    );
  }

  // ==========================================================
  // Check the exact favorite identity.
  // ==========================================================

  Future<bool> isFavorite({
    required String id,
    required FavoriteType type,
  }) {
    return _runSerialized<bool>(() async {
      _validateIdentity(id);

      final items = await _loadOrSeed();

      _ensureAvailable();

      return items.any(
            (item) =>
        item.id == id &&
            item.type == type,
      );
    });
  }

  // ==========================================================
  // Toggle a favorite.
  //
  // Every toggle uses the latest verified local collection.
  //
  // Never automatically retry an uncertain toggle.
  // ==========================================================

  Future<bool> toggleFavorite(
      FavoriteItemEntity item,
      ) {
    late final FavoriteItemModel snapshot;

    try {
      _ensureAvailable();

      // Freeze caller-owned data before entering the queue.

      snapshot = _snapshotFavorite(item);
    } catch (error, stackTrace) {
      return Future<bool>.error(
        error,
        stackTrace,
      );
    }

    return _runSerialized<bool>(() async {
      final items = await _loadOrSeed();

      _ensureAvailable();

      final existingIndex = items.indexWhere(
            (element) =>
        element.id == snapshot.id &&
            element.type == snapshot.type,
      );

      final bool isNowFavorite;

      if (existingIndex >= 0) {
        items.removeAt(existingIndex);

        isNowFavorite = false;
      } else {
        items.insert(0, snapshot);

        isNowFavorite = true;
      }

      await _commit(items);

      _ensureAvailable();

      return isNowFavorite;
    });
  }

  // ==========================================================
  // Remove an exact favorite identity.
  //
  // Repeated removal remains idempotent.
  // ==========================================================

  Future<void> removeFavorite({
    required String id,
    required FavoriteType type,
  }) {
    return _runSerialized<void>(() async {
      _validateIdentity(id);

      final items = await _loadOrSeed();

      _ensureAvailable();

      final previousLength = items.length;

      items.removeWhere(
            (item) =>
        item.id == id &&
            item.type == type,
      );

      // Avoid writing an unchanged collection.

      if (items.length == previousLength) {
        return;
      }

      await _commit(items);

      _ensureAvailable();
    });
  }

  // ==========================================================
  // Dispose the local data source.
  //
  // Reject new operations and wait for the existing
  // operation queue to settle before closing the stream.
  // ==========================================================

  Future<void> dispose() {
    final existing = _disposeFuture;

    if (existing != null) {
      return existing;
    }

    _disposed = true;

    return _disposeFuture = _dispose();
  }



  Future<void> _dispose() async {
    try {
      final pendingOperation = _operationQueue;

      if (pendingOperation != null) {
        await pendingOperation;
      }
    } finally {
      _operationQueue = null;

      _cache = null;

      _requiresStorageReload = false;

      _storageStatusUnconfirmed = false;

      await _controller.close();
    }
  }


}
