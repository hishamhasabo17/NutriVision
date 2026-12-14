
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/favorites/data/datasources/favorites_local_datasource.dart';
import 'package:nutrivision/features/favorites/data/datasources/favorites_remote_datasource.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';

class FavoritesRepositoryImpl
    implements FavoritesRepository {
  final FavoritesLocalDataSource localDataSource;

  final FavoritesRemoteDataSource? remoteDataSource;

  final FirebaseAuth? firebaseAuth;

  final AuthSessionService? authSessionService;

  const FavoritesRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.firebaseAuth,
    this.authSessionService,
  }) : assert(
  (remoteDataSource == null) ==
      (firebaseAuth == null),
  );

  // ==========================================================
  // Storage configuration.
  // ==========================================================

  bool get _useRemote =>
      remoteDataSource != null;

  String? get _currentUid =>
      firebaseAuth?.currentUser?.uid;

  // ==========================================================
  // Require a valid authenticated remote account.
  // ==========================================================

  String _requireUid() {
    final uid = _currentUid;

    if (uid == null || uid.trim().isEmpty) {
      throw const AuthSessionRequiredException();
    }

    return uid;
  }

  // ==========================================================
  // Capture the original authentication session.
  //
  // Production uses central session tracking.
  // Legacy constructors retain UID-based compatibility.
  // ==========================================================

  AuthSessionSnapshot? _captureSession() {
    return authSessionService?.capture();
  }

  // ==========================================================
  // Validate the original session and account identity.
  // ==========================================================

  void _ensureSession({
    required AuthSessionSnapshot? session,
    required String? expectedUid,
  }) {
    final service = authSessionService;

    if (service != null) {
      if (session == null) {
        throw const AuthSessionChangedException();
      }

      service.ensureCurrent(session);

      if (!session.isAuthenticated) {
        throw const AuthSessionRequiredException();
      }

      if (_useRemote &&
          session.uid != expectedUid) {
        throw const AuthSessionChangedException();
      }
    }

    if (_useRemote) {
      if (expectedUid == null ||
          expectedUid.trim().isEmpty) {
        throw const AuthSessionRequiredException();
      }

      if (_currentUid != expectedUid) {
        throw const AuthSessionChangedException();
      }
    }
  }

  // ==========================================================
  // Execute a repository operation within the
  // originally captured authentication session.
  // ==========================================================

  Future<T> _runWithSession<T>(
      Future<T> Function(String? uid) operation,
      ) async {
    final session = _captureSession();

    final uid = _useRemote
        ? _requireUid()
        : null;

    _ensureSession(
      session: session,
      expectedUid: uid,
    );

    try {
      final result = await operation(uid);

      // Reject results from an invalidated session.

      _ensureSession(
        session: session,
        expectedUid: uid,
      );

      return result;
    } catch (_) {
      // Authentication failures take precedence over
      // ordinary storage or network failures.

      _ensureSession(
        session: session,
        expectedUid: uid,
      );

      rethrow;
    }
  }

  // ==========================================================
  // Favorite identity validation.
  // ==========================================================

  static void _validateIdentity(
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
  // Validate a complete favorite collection.
  //
  // Do not silently drop malformed entries and report
  // their absence as a confirmed favorite status.
  // ==========================================================

  static List<FavoriteItemEntity>
  _validateCollection(
      Iterable<FavoriteItemEntity> items,
      ) {
    final identities =
    <FavoriteType, Set<String>>{};

    final result = <FavoriteItemEntity>[];

    for (final item in items) {
      _validateIdentity(item.id);

      if (item.title.trim().isEmpty) {
        throw const FormatException(
          'Invalid favorite content.',
        );
      }

      final ids = identities.putIfAbsent(
        item.type,
            () => <String>{},
      );

      if (!ids.add(item.id)) {
        throw const FormatException(
          'Duplicate favorite identity.',
        );
      }

      result.add(item);
    }

    return List<FavoriteItemEntity>.unmodifiable(
      result,
    );
  }

  // ==========================================================
  // Retrieve all favorites.
  //
  // Never convert authentication or persistence failures
  // into a successfully loaded empty collection.
  // ==========================================================

  @override
  Future<List<FavoriteItemEntity>> getFavorites() {
    // Preserve the original signed-out read behavior.
    //
    // This represents guest mode, not the confirmed
    // favorites collection of an authenticated account.

    if (_useRemote && _currentUid == null) {
      return Future<List<FavoriteItemEntity>>.value(
        const <FavoriteItemEntity>[],
      );
    }

    return _runWithSession<List<FavoriteItemEntity>>(
          (uid) async {
        final items = _useRemote
            ? await remoteDataSource!.getFavorites(
          uid: uid!,
        )
            : await localDataSource.getFavorites();

        return _validateCollection(items);
      },
    );
  }

  // ==========================================================
  // Check an exact favorite identity.
  //
  // A remote account's favorite status must come from
  // the confirmed remote data source.
  // ==========================================================

  @override
  Future<bool> isFavorite({
    required String id,
    required FavoriteType type,
  }) {
    if (_useRemote && _currentUid == null) {
      return Future<bool>.error(
        const AuthSessionRequiredException(),
      );
    }

    return _runWithSession<bool>(
          (uid) async {
        _validateIdentity(id);

        if (!_useRemote) {
          return localDataSource.isFavorite(
            id: id,
            type: type,
          );
        }

        return remoteDataSource!.isFavorite(
          uid: uid!,
          id: id,
          type: type,
        );
      },
    );
  }

  // ==========================================================
  // Toggle a favorite within the original session.
  //
  // Never retry a complete toggle automatically:
  // repeating an uncertain toggle may reverse the
  // effect of the original operation.
  // ==========================================================

  @override
  Future<bool> toggleFavorite(
      FavoriteItemEntity item,
      ) {
    return _runWithSession<bool>(
          (uid) async {
        _validateIdentity(item.id);

        if (item.title.trim().isEmpty) {
          throw ArgumentError(
            'Invalid favorite title.',
          );
        }

        if (!_useRemote) {
          return localDataSource.toggleFavorite(
            item,
          );
        }

        return remoteDataSource!.toggleFavorite(
          uid: uid!,
          item: item,
        );
      },
    );
  }

  // ==========================================================
  // Remove an exact favorite identity.
  // ==========================================================

  @override
  Future<void> removeFavorite({
    required String id,
    required FavoriteType type,
  }) {
    return _runWithSession<void>(
          (uid) async {
        _validateIdentity(id);

        if (!_useRemote) {
          await localDataSource.removeFavorite(
            id: id,
            type: type,
          );

          return;
        }

        await remoteDataSource!.removeFavorite(
          uid: uid!,
          id: id,
          type: type,
        );
      },
    );
  }

  // ==========================================================
  // Observe favorites within a single authentication
  // session.
  //
  // Do not automatically adopt another account inside
  // an existing account-owned subscription.
  // ==========================================================

  @override
  Stream<List<FavoriteItemEntity>> watchFavorites() {
    return Stream<List<FavoriteItemEntity>>.multi(
          (controller) {
        StreamSubscription<List<FavoriteItemEntity>>?
        favoritesSubscription;

        StreamSubscription<AuthSessionSnapshot>?
        sessionSubscription;

        StreamSubscription<User?>?
        legacyAuthSubscription;

        AuthSessionSnapshot? session;

        String? expectedUid;

        bool stopped = false;

        Future<void>? cancellationFuture;

        // ====================================================
        // Safely cancel an individual subscription.
        // ====================================================

        Future<void> cancelSubscription(
            StreamSubscription<dynamic>? subscription,
            ) async {
          try {
            await subscription?.cancel();
          } catch (_) {
            // Cancellation failures must not reactivate
            // a stopped subscription.
          }
        }

        // ====================================================
        // Release all subscription resources.
        // ====================================================

        Future<void> cancelSubscriptions() {
          final existing = cancellationFuture;

          if (existing != null) {
            return existing;
          }

          final favorites =
              favoritesSubscription;

          final authentication =
              sessionSubscription;

          final legacyAuthentication =
              legacyAuthSubscription;

          favoritesSubscription = null;

          sessionSubscription = null;

          legacyAuthSubscription = null;

          cancellationFuture = Future.wait<void>([
            cancelSubscription(favorites),

            cancelSubscription(authentication),

            cancelSubscription(
              legacyAuthentication,
            ),
          ]).then<void>((_) {});

          return cancellationFuture!;
        }

        // ====================================================
        // Permanently terminate an invalid subscription.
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

        void stopNormally() {
          if (stopped) {
            return;
          }

          stopped = true;

          controller.closeSync();

          unawaited(
            cancelSubscriptions(),
          );
        }

        // ====================================================
        // Verify the original subscription session.
        // ====================================================

        bool isCurrentSession() {
          if (stopped) {
            return false;
          }

          try {
            _ensureSession(
              session: session,
              expectedUid: expectedUid,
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
        // Handle consumer cancellation.
        // ====================================================

        controller.onCancel = () {
          stopped = true;

          return cancelSubscriptions();
        };

        // ====================================================
        // Start a new session-owned subscription.
        // ====================================================

        try {
          // Preserve signed-out guest behavior without
          // observing any authenticated user's collection.

          if (_useRemote &&
              _currentUid == null) {
            controller.addSync(
              const <FavoriteItemEntity>[],
            );

            stopNormally();

            return;
          }

          session = _captureSession();

          expectedUid = _useRemote
              ? _requireUid()
              : null;

          if (!isCurrentSession()) {
            return;
          }

          final service = authSessionService;

          // ==================================================
          // Production authentication session tracking.
          // ==================================================

          if (service != null) {
            sessionSubscription =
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

          // ==================================================
          // Legacy UID tracking.
          //
          // Central tracking is required to detect
          // same-UID authentication transitions reliably.
          // ==================================================

          if (service == null &&
              _useRemote) {
            legacyAuthSubscription =
                firebaseAuth!
                    .authStateChanges()
                    .listen(
                      (user) {
                    if (stopped) {
                      return;
                    }

                    if (user?.uid != expectedUid) {
                      stopWithError(
                        const AuthSessionChangedException(),
                        StackTrace.current,
                      );

                      return;
                    }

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

          // ==================================================
          // Observe the selected storage implementation.
          //
          // No artificial empty collection is emitted
          // before the first confirmed storage event.
          // ==================================================

          final stream = _useRemote
              ? remoteDataSource!.watchFavorites(
            uid: expectedUid!,
          )
              : localDataSource.watchFavorites();

          favoritesSubscription = stream.listen(
                (items) {
              if (!isCurrentSession()) {
                return;
              }

              try {
                final validated =
                _validateCollection(items);

                if (!isCurrentSession()) {
                  return;
                }

                controller.addSync(validated);
              } catch (error, stackTrace) {
                if (!isCurrentSession()) {
                  return;
                }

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

              if (error is AuthSessionChangedException ||
                  error is AuthSessionRequiredException) {
                stopWithError(
                  error,
                  stackTrace,
                );

                return;
              }

              // Preserve uncertainty and persistence
              // failures instead of replacing them with [].

              controller.addErrorSync(
                error,
                stackTrace,
              );
            },

            onDone: () {
              if (!isCurrentSession()) {
                return;
              }

              stopNormally();
            },
          );

          // Revalidate after attaching the listeners.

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
}
