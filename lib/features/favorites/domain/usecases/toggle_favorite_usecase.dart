
import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';

// ============================================================
// Toggle favorite use case.
//
// Execute favorite mutations within the originally
// captured authentication session.
// ============================================================

class ToggleFavoriteUseCase {
  final FavoritesRepository repository;

  final AuthSessionService? authSessionService;

  const ToggleFavoriteUseCase(
      this.repository, {
        this.authSessionService,
      });

  // ==========================================================
  // Validate the requested favorite identity.
  // ==========================================================

  static void _validateItem(
      FavoriteItemEntity item,
      ) {
    if (item.id.trim().isEmpty ||
        item.id != item.id.trim()) {
      throw ArgumentError(
        'Invalid favorite identity.',
      );
    }

    if (item.title.trim().isEmpty) {
      throw ArgumentError(
        'Invalid favorite title.',
      );
    }
  }

  // ==========================================================
  // Validate the originally captured session.
  // ==========================================================

  static void _ensureSession(
      AuthSessionService service,
      AuthSessionSnapshot session,
      ) {
    service.ensureCurrent(session);

    if (!session.isAuthenticated) {
      throw const AuthSessionRequiredException();
    }
  }

  // ==========================================================
  // Toggle a favorite.
  //
  // Never automatically retry this operation because
  // a toggle is not an idempotent mutation.
  // ==========================================================

  Future<bool> call(
      FavoriteItemEntity item,
      ) async {
    final service = authSessionService;

    // ========================================================
    // Legacy compatibility.
    //
    // Preserve independently constructed use cases
    // and existing unit test constructors.
    // ========================================================

    if (service == null) {
      _validateItem(item);

      return repository.toggleFavorite(item);
    }

    // ========================================================
    // Capture the original authentication session.
    // ========================================================

    final session = service.capture();

    _ensureSession(
      service,
      session,
    );

    try {
      _validateItem(item);

      _ensureSession(
        service,
        session,
      );

      // Execute exactly one favorite toggle.

      final result =
      await repository.toggleFavorite(
        item,
      );

      // Never report a stale operation as successful.

      _ensureSession(
        service,
        session,
      );

      return result;
    } catch (_) {
      // Prefer authentication failures when the original
      // session changed during an asynchronous operation.

      _ensureSession(
        service,
        session,
      );

      rethrow;
    }
  }
}
