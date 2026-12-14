
import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';

import 'package:nutrivision/features/favorites/data/models/favorite_item_model.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';

// ============================================================
// Remote favorites data source.
//
// Firestore persistence with authentication-session protection,
// transaction validation and confirmed snapshot handling.
// ============================================================

class FavoritesRemoteDataSource {
  static const int _schemaVersion = 1;

  static const int _maxDocumentIdBytes = 1500;

  final FirebaseFirestore firestore;

  final AuthSessionService? authSessionService;

  const FavoritesRemoteDataSource({
    required this.firestore,
    this.authSessionService,
  });

  // ==========================================================
  // Authentication session protection.
  // ==========================================================

  AuthSessionSnapshot? _captureSession(
      String uid,
      ) {
    _validateUid(uid);

    final service = authSessionService;

    // Preserve compatibility with legacy callers
    // and independently constructed data sources.

    if (service == null) {
      return null;
    }

    final session = service.capture();

    _ensureSession(
      uid: uid,
      session: session,
    );

    return session;
  }

  void _ensureSession({
    required String uid,
    required AuthSessionSnapshot? session,
  }) {
    _validateUid(uid);

    final service = authSessionService;

    if (service == null) {
      return;
    }

    if (session == null) {
      throw const AuthSessionChangedException();
    }

    service.ensureCurrent(session);

    if (!session.isAuthenticated ||
        session.uid != uid) {
      throw const AuthSessionChangedException();
    }
  }

  // ==========================================================
  // Execute an operation within the original session.
  //
  // Authentication failures take precedence over
  // ordinary Firestore and persistence failures.
  // ==========================================================

  Future<T> _runWithSession<T>({
    required String uid,
    required Future<T> Function(
        AuthSessionSnapshot? session,
        ) operation,
  }) async {
    final session = _captureSession(uid);

    _ensureSession(
      uid: uid,
      session: session,
    );

    try {
      final result = await operation(session);

      _ensureSession(
        uid: uid,
        session: session,
      );

      return result;
    } catch (_) {
      _ensureSession(
        uid: uid,
        session: session,
      );

      rethrow;
    }
  }

  // ==========================================================
  // User identity validation.
  // ==========================================================

  static void _validateUid(
      String uid,
      ) {
    if (uid.trim().isEmpty) {
      throw const AuthSessionRequiredException();
    }

    if (uid != uid.trim() ||
        uid.contains('/') ||
        uid == '.' ||
        uid == '..' ||
        utf8.encode(uid).length >
            _maxDocumentIdBytes) {
      throw ArgumentError(
        'Invalid authenticated user identity.',
      );
    }
  }

  // ==========================================================
  // Favorite identity validation.
  // ==========================================================

  static void _validateFavoriteId(
      String id,
      ) {
    if (id.trim().isEmpty ||
        id != id.trim()) {
      throw ArgumentError(
        'Invalid favorite identity.',
      );
    }
  }

  // ==========================================================
  // Each account has an isolated favorites collection.
  //
  // Preserve the existing Firestore collection structure.
  // ==========================================================

  CollectionReference<Map<String, dynamic>>
  _collection(
      String uid,
      ) {
    _validateUid(uid);

    return firestore
        .collection('users')
        .doc(uid)
        .collection('favorites');
  }

  // ==========================================================
  // Generate the canonical favorite document ID.
  //
  // FavoriteType remains part of the identity so foods,
  // meals and recipes may safely share the same original ID.
  // ==========================================================

  String _documentId({
    required String id,
    required FavoriteType type,
  }) {
    _validateFavoriteId(id);

    final encodedId = base64Url
        .encode(
      utf8.encode(id),
    )
        .replaceAll('=', '');

    final documentId =
        '${type.name}_$encodedId';

    if (utf8.encode(documentId).length >
        _maxDocumentIdBytes) {
      throw ArgumentError(
        'Favorite document identity is too long.',
      );
    }

    return documentId;
  }

  DocumentReference<Map<String, dynamic>>
  _document({
    required String uid,
    required String id,
    required FavoriteType type,
  }) {
    return _collection(uid).doc(
      _documentId(
        id: id,
        type: type,
      ),
    );
  }

  // ==========================================================
  // Favorite validation.
  // ==========================================================

  static void _validateFavoriteContent(
      FavoriteItemEntity item,
      ) {
    _validateFavoriteId(item.id);

    if (item.title.trim().isEmpty) {
      throw const FormatException(
        'Invalid favorite title.',
      );
    }
  }

  // ==========================================================
  // Capture detached favorite data before persistence.
  //
  // Firestore may retry transaction callbacks. The original
  // payload must remain stable across all attempts.
  // ==========================================================

  static FavoriteItemModel _snapshotFavorite(
      FavoriteItemEntity item,
      ) {
    _validateFavoriteContent(item);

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

    _validateFavoriteContent(snapshot);

    if (snapshot.id != item.id ||
        snapshot.type != item.type) {
      throw const FormatException(
        'Favorite snapshot identity changed.',
      );
    }

    return snapshot;
  }

  // ==========================================================
  // Validate recipe snapshots before creating favorites.
  //
  // Existing legacy favorites without complete snapshots
  // remain removable.
  // ==========================================================

  static void _validateNewFavorite(
      FavoriteItemEntity item,
      ) {
    _validateFavoriteContent(item);

    if (item.type != FavoriteType.recipe) {
      return;
    }

    final recipe = item.recipeSnapshot;

    if (!item.hasRecipeSnapshot ||
        recipe == null ||
        recipe.id != item.id ||
        recipe.title.trim().isEmpty ||
        !recipe.rating.isFinite ||
        recipe.rating < 0 ||
        recipe.rating > 5 ||
        recipe.calories < 0 ||
        recipe.proteinGrams < 0 ||
        recipe.carbsGrams < 0 ||
        recipe.fatGrams < 0 ||
        recipe.ingredients.isEmpty ||
        recipe.steps.isEmpty ||
        recipe.ingredients.any(
              (ingredient) =>
          ingredient.trim().isEmpty,
        ) ||
        recipe.steps.any(
              (step) =>
          step.trim().isEmpty,
        )) {
      throw const FormatException(
        'Invalid favorite recipe snapshot.',
      );
    }
  }

  // ==========================================================
  // Firestore snapshot confirmation.
  //
  // A locally cached result or a pending local write is
  // not authoritative confirmation of favorite status.
  // ==========================================================

  static bool _isConfirmedSnapshot(
      SnapshotMetadata metadata,
      ) {
    return !metadata.isFromCache &&
        !metadata.hasPendingWrites;
  }

  static NutriAiFailure _unconfirmedFailure(
      NutriAiOperation operation,
      ) {
    return NutriAiFailure(
      type: NutriAiFailureType.persistence,
      operation: operation,
    );
  }

  static void _ensureConfirmedSnapshot(
      SnapshotMetadata metadata, {
        required NutriAiOperation operation,
      }) {
    if (!_isConfirmedSnapshot(metadata)) {
      throw _unconfirmedFailure(operation);
    }
  }

  // ==========================================================
  // Retrieve all favorites from the server.
  //
  // Do not silently fall back to cached account data.
  // ==========================================================

  Future<List<FavoriteItemEntity>> getFavorites({
    required String uid,
  }) {
    return _runWithSession<List<FavoriteItemEntity>>(
      uid: uid,
      operation: (session) async {
        _ensureSession(
          uid: uid,
          session: session,
        );

        final snapshot = await _collection(uid)
            .orderBy(
          'createdAt',
          descending: true,
        )
            .get(
          const GetOptions(
            source: Source.server,
          ),
        );

        _ensureSession(
          uid: uid,
          session: session,
        );

        _ensureConfirmedSnapshot(
          snapshot.metadata,
          operation:
          NutriAiOperation.syncRecipeFavorite,
        );

        final items = _parseSnapshot(snapshot);

        _ensureSession(
          uid: uid,
          session: session,
        );

        return items;
      },
    );
  }

  // ==========================================================
  // Check the exact favorite identity on the server.
  //
  // Never interpret cached absence as confirmed absence.
  // ==========================================================

  Future<bool> isFavorite({
    required String uid,
    required String id,
    required FavoriteType type,
  }) {
    return _runWithSession<bool>(
      uid: uid,
      operation: (session) async {
        final reference = _document(
          uid: uid,
          id: id,
          type: type,
        );

        _ensureSession(
          uid: uid,
          session: session,
        );

        final snapshot = await reference.get(
          const GetOptions(
            source: Source.server,
          ),
        );

        _ensureSession(
          uid: uid,
          session: session,
        );

        _ensureConfirmedSnapshot(
          snapshot.metadata,
          operation:
          NutriAiOperation.syncRecipeFavorite,
        );

        if (!snapshot.exists) {
          return false;
        }

        final item = _parseDocument(snapshot);

        if (item.id != id ||
            item.type != type) {
          throw const FormatException(
            'Unexpected favorite identity.',
          );
        }

        return true;
      },
    );
  }

  // ==========================================================
  // Atomically toggle a favorite.
  //
  // Validate the original session before and after
  // every asynchronous transaction read.
  //
  // Never automatically repeat a complete toggle after
  // an uncertain persistence result.
  // ==========================================================

  Future<bool> toggleFavorite({
    required String uid,
    required FavoriteItemEntity item,
  }) {
    return _runWithSession<bool>(
      uid: uid,
      operation: (session) async {
        final reference = _document(
          uid: uid,
          id: item.id,
          type: item.type,
        );

        // Capture a stable payload before entering
        // the potentially retried transaction.

        final model = _snapshotFavorite(item);

        final payload =
        Map<String, dynamic>.unmodifiable(
          model.toJson(),
        );

        _ensureSession(
          uid: uid,
          session: session,
        );

        final result =
        await firestore.runTransaction<bool>(
              (transaction) async {
            // Firestore may invoke this callback
            // more than once after transaction conflicts.

            _ensureSession(
              uid: uid,
              session: session,
            );

            final snapshot = await transaction.get(
              reference,
            );

            _ensureSession(
              uid: uid,
              session: session,
            );

            // ==================================================
            // Existing favorite: remove it.
            // ==================================================

            if (snapshot.exists) {
              // Existing legacy favorites must remain
              // removable even without a recipe snapshot.

              _ensureSession(
                uid: uid,
                session: session,
              );

              transaction.delete(reference);

              return false;
            }

            // ==================================================
            // New favorite: validate before persistence.
            // ==================================================

            _validateNewFavorite(model);

            _ensureSession(
              uid: uid,
              session: session,
            );

            transaction.set(
              reference,
              {
                ...payload,

                'schemaVersion': _schemaVersion,

                'createdAt':
                FieldValue.serverTimestamp(),

                'updatedAt':
                FieldValue.serverTimestamp(),
              },
            );

            return true;
          },
        );

        // A completed write must not update an invalidated
        // caller or be reported as belonging to a new session.

        _ensureSession(
          uid: uid,
          session: session,
        );

        return result;
      },
    );
  }

  // ==========================================================
  // Remove a specific favorite.
  //
  // Use a guarded transaction instead of an unguarded
  // document delete. Repeated removal is idempotent.
  // ==========================================================

  Future<void> removeFavorite({
    required String uid,
    required String id,
    required FavoriteType type,
  }) {
    return _runWithSession<void>(
      uid: uid,
      operation: (session) async {
        final reference = _document(
          uid: uid,
          id: id,
          type: type,
        );

        _ensureSession(
          uid: uid,
          session: session,
        );

        await firestore.runTransaction<void>(
              (transaction) async {
            _ensureSession(
              uid: uid,
              session: session,
            );

            final snapshot =
            await transaction.get(
              reference,
            );

            _ensureSession(
              uid: uid,
              session: session,
            );

            if (!snapshot.exists) {
              return;
            }

            _ensureSession(
              uid: uid,
              session: session,
            );

            transaction.delete(reference);
          },
        );

        _ensureSession(
          uid: uid,
          session: session,
        );
      },
    );
  }

  // ==========================================================
  // Observe server-confirmed favorites.
  //
  // Every subscription belongs to a single originally
  // captured authentication session.
  //
  // A subscription must never automatically adopt
  // another user's session.
  // ==========================================================

  Stream<List<FavoriteItemEntity>> watchFavorites({
    required String uid,
  }) {
    return Stream<List<FavoriteItemEntity>>.multi(
          (controller) {
        StreamSubscription<
            QuerySnapshot<Map<String, dynamic>>>?
        favoritesSubscription;

        StreamSubscription<AuthSessionSnapshot>?
        authSubscription;

        AuthSessionSnapshot? session;

        bool stopped = false;

        bool reportedUnconfirmedStatus = false;

        Future<void>? cancellationFuture;

        // ====================================================
        // Safely cancel all subscriptions.
        // ====================================================

        Future<void> cancelSubscriptions() {
          final existing = cancellationFuture;

          if (existing != null) {
            return existing;
          }

          final favorites =
              favoritesSubscription;

          final authentication =
              authSubscription;

          favoritesSubscription = null;

          authSubscription = null;

          cancellationFuture = Future.wait<void>([
            if (favorites != null)
              favorites.cancel(),

            if (authentication != null)
              authentication.cancel(),
          ]).then<void>(
                (_) {},
            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              // Cancellation failures must not
              // restore a stopped subscription.
            },
          );

          return cancellationFuture!;
        }

        // ====================================================
        // Stop the original session permanently.
        // ====================================================

        void stopWithError(
            Object error,
            StackTrace stackTrace,
            ) {
          if (stopped) {
            return;
          }

          stopped = true;

          controller.addErrorSync(
            error,
            stackTrace,
          );

          controller.closeSync();

          unawaited(
            cancelSubscriptions(),
          );
        }

        // ====================================================
        // Revalidate the original session.
        // ====================================================

        bool isCurrentSession() {
          if (stopped) {
            return false;
          }

          try {
            _ensureSession(
              uid: uid,
              session: session,
            );

            return true;
          } catch (error, stackTrace) {
            stopWithError(
              error,
              stackTrace,
            );

            return false;
          }
        }

        // ====================================================
        // Handle loss of confirmation.
        //
        // Report uncertainty as an error event, not as
        // an empty favorites collection.
        //
        // Keep observing so a later confirmed snapshot
        // can restore the current status.
        // ====================================================

        void reportUnconfirmedStatus() {
          if (stopped ||
              reportedUnconfirmedStatus) {
            return;
          }

          reportedUnconfirmedStatus = true;

          controller.addErrorSync(
            _unconfirmedFailure(
              NutriAiOperation.syncRecipeFavorite,
            ),
          );
        }

        // ====================================================
        // Consumer cancellation.
        // ====================================================

        controller.onCancel = () {
          stopped = true;

          return cancelSubscriptions();
        };

        // ====================================================
        // Start the guarded subscription.
        // ====================================================

        try {
          session = _captureSession(uid);

          final service = authSessionService;

          if (service != null) {
            authSubscription =
                service.changes.listen(
                      (_) {
                    isCurrentSession();
                  },

                  onError: (
                      Object error,
                      StackTrace stackTrace,
                      ) {
                    stopWithError(
                      const AuthSessionChangedException(),
                      stackTrace,
                    );
                  },

                  onDone: () {
                    stopWithError(
                      const AuthSessionChangedException(),
                      StackTrace.current,
                    );
                  },
                );
          }

          if (!isCurrentSession()) {
            return;
          }

          favoritesSubscription = _collection(uid)
              .orderBy(
            'createdAt',
            descending: true,
          )
              .snapshots(
            includeMetadataChanges: true,
          )
              .listen(
                (snapshot) {
              if (!isCurrentSession()) {
                return;
              }

              // Cached or pending data must not be
              // published as confirmed favorite status.

              if (!_isConfirmedSnapshot(
                snapshot.metadata,
              )) {
                reportUnconfirmedStatus();

                return;
              }

              try {
                final items =
                _parseSnapshot(snapshot);

                if (!isCurrentSession()) {
                  return;
                }

                reportedUnconfirmedStatus =
                false;

                controller.addSync(items);
              } catch (error, stackTrace) {
                if (!isCurrentSession()) {
                  return;
                }

                reportedUnconfirmedStatus =
                true;

                controller.addErrorSync(
                  error,
                  stackTrace,
                );
              }
            },

            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              if (!isCurrentSession()) {
                return;
              }

              reportedUnconfirmedStatus =
              true;

              controller.addErrorSync(
                error,
                stackTrace,
              );
            },

            onDone: () {
              if (!isCurrentSession()) {
                return;
              }

              stopWithError(
                _unconfirmedFailure(
                  NutriAiOperation.syncRecipeFavorite,
                ),
                StackTrace.current,
              );
            },
          );

          // Revalidate after attaching both listeners.

          isCurrentSession();
        } catch (error, stackTrace) {
          stopWithError(
            error,
            stackTrace,
          );
        }
      },

      isBroadcast: true,
    );
  }

  // ==========================================================
  // Parse an exact Firestore favorite document.
  //
  // Validate canonical document identity and schema.
  // ==========================================================

  FavoriteItemModel _parseDocument(
      DocumentSnapshot<Map<String, dynamic>> document,
      ) {
    final data = document.data();

    if (!document.exists || data == null) {
      throw const FormatException(
        'Missing favorite document data.',
      );
    }

    final schemaVersion =
    data['schemaVersion'];

    // Allow existing legacy documents without
    // a schemaVersion field.

    if (schemaVersion != null &&
        schemaVersion != _schemaVersion) {
      throw const FormatException(
        'Unsupported favorite schema version.',
      );
    }

    final item =
    FavoriteItemModel.fromJson(data);

    _validateFavoriteContent(item);

    final expectedDocumentId = _documentId(
      id: item.id,
      type: item.type,
    );

    if (document.id != expectedDocumentId) {
      throw const FormatException(
        'Favorite document identity mismatch.',
      );
    }

    return _snapshotFavorite(item);
  }

  // ==========================================================
  // Parse a complete confirmed favorites collection.
  //
  // Never silently discard malformed entries and then
  // report their absence as a confirmed result.
  // ==========================================================

  List<FavoriteItemEntity> _parseSnapshot(
      QuerySnapshot<Map<String, dynamic>> snapshot,
      ) {
    final items = <FavoriteItemEntity>[];

    final identities =
    <FavoriteType, Set<String>>{};

    for (final document in snapshot.docs) {
      final item = _parseDocument(document);

      final ids = identities.putIfAbsent(
        item.type,
            () => <String>{},
      );

      if (!ids.add(item.id)) {
        throw const FormatException(
          'Duplicate favorite identity.',
        );
      }

      items.add(item);
    }

    return List<FavoriteItemEntity>.unmodifiable(
      items,
    );
  }
}
