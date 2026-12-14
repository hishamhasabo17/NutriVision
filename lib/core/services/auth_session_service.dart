// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

// ==========================================================
// Authentication session exception.
// ==========================================================

class AuthSessionChangedException implements Exception {
  const AuthSessionChangedException();

  @override
  String toString() {
    return 'Authentication session changed.';
  }
}

// ==========================================================
// Missing authenticated session exception.
// ==========================================================

class AuthSessionRequiredException implements Exception {
  const AuthSessionRequiredException();

  @override
  String toString() {
    return 'An authenticated session is required.';
  }
}

// ==========================================================
// Immutable authentication session snapshot.
// ==========================================================

class AuthSessionSnapshot {
  final String? uid;

  final int generation;

  final Object _owner;

  const AuthSessionSnapshot._({
    required this.uid,
    required this.generation,
    required Object owner,
  }) : _owner = owner;

  bool get isAuthenticated =>
      uid != null && uid!.trim().isNotEmpty;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AuthSessionSnapshot &&
            identical(other._owner, _owner) &&
            other.uid == uid &&
            other.generation == generation;
  }

  @override
  int get hashCode =>
      Object.hash(_owner, uid, generation);
}

// ==========================================================
// Central authentication session service.
//
// Responsibilities:
// - Track authentication transitions.
// - Distinguish sessions belonging to the same UID.
// - Capture immutable session snapshots.
// - Validate asynchronous operation ownership.
// - Notify consumers when a session becomes invalid.
// - Support explicit mock mode without Firebase access.
// ==========================================================

class AuthSessionService {
  static const String _defaultMockUid =
      'nutrivision_mock_user';

  final FirebaseAuth? _auth;

  final bool isMock;

  final Object _owner = Object();

  final StreamController<AuthSessionSnapshot>
  _changesController =
  StreamController<AuthSessionSnapshot>.broadcast();

  StreamSubscription<User?>? _authSubscription;

  String? _uid;

  int _generation = 0;

  bool _disposed = false;

  bool _trackingHealthy = true;
  bool _isTransitioning = false;
  Future<void>? _disposeFuture;

  // ========================================================
  // Live mode.
  // ========================================================

  AuthSessionService({
    required FirebaseAuth auth,
  })  : _auth = auth,
        isMock = false {
    _uid = _normalizeUid(
      auth.currentUser?.uid,
    );

    _authSubscription = auth.authStateChanges().listen(
      _onAuthenticationChanged,
      onError: (
          Object error,
          StackTrace stackTrace,
          ) {
        _onTrackingUnavailable();
      },
      onDone: _onTrackingUnavailable,
    );
  }

  // ========================================================
  // Explicit mock mode.
  //
  // Mock mode uses a stable synthetic identity and does
  // not initialize or subscribe to Firebase Authentication.
  // ========================================================

  AuthSessionService.mock({
    String uid = _defaultMockUid,
  })  : _auth = null,
        isMock = true {
    final normalized = _normalizeUid(uid);

    if (normalized == null) {
      throw ArgumentError.value(
        uid,
        'uid',
        'Mock session UID must not be empty.',
      );
    }

    _uid = normalized;
  }

  // ========================================================
  // Public state.
  // ========================================================

  bool get isDisposed => _disposed;
  bool get isTransitioning => _isTransitioning;
  bool get isTrackingHealthy =>
      !_disposed &&
          _trackingHealthy &&
          !_isTransitioning;

  String? get currentUid =>
      currentSession.uid;

  int get generation =>
      currentSession.generation;

  bool get isAuthenticated =>
      currentSession.isAuthenticated;

  // ========================================================
  // Current session snapshot.
  // ========================================================

  AuthSessionSnapshot get currentSession {
    _ensureAvailable();

    _synchronizeCurrentUser();

    return _createSnapshot();
  }

  // ========================================================
  // Future session changes.
  //
  // This broadcast stream emits transitions.
  // Consumers should use currentSession to obtain
  // the initial snapshot.
  // ========================================================

  Stream<AuthSessionSnapshot> get changes =>
      _changesController.stream;

  // ========================================================
  // Capture the session before an operation.
  // ========================================================

  AuthSessionSnapshot capture({
    bool requireAuthenticated = true,
  }) {
    final snapshot = currentSession;

    if (!_trackingHealthy || _isTransitioning) {
      throw const AuthSessionChangedException();
    }

    if (requireAuthenticated &&
        !snapshot.isAuthenticated) {
      throw const AuthSessionRequiredException();
    }

    return snapshot;
  }

  // ========================================================
  // Validate a previously captured session.
  // ========================================================

  bool isCurrent(
      AuthSessionSnapshot snapshot, {
        bool requireAuthenticated = true,
      }) {
    if (_disposed ||
        !_trackingHealthy ||
        _isTransitioning) {
      return false;
    }

    _synchronizeCurrentUser();

    final current = _createSnapshot();

    if (requireAuthenticated &&
        !current.isAuthenticated) {
      return false;
    }

    return current == snapshot;
  }

  // ========================================================
  // Throw when a session is no longer valid.
  // ========================================================

  void ensureCurrent(
      AuthSessionSnapshot snapshot, {
        bool requireAuthenticated = true,
      }) {
    if (!isCurrent(
      snapshot,
      requireAuthenticated: requireAuthenticated,
    )) {
      throw const AuthSessionChangedException();
    }
  }

  // ========================================================
  // Explicit invalidation.
  //
  // Can be used by an authentication coordinator when
  // an explicit session boundary needs to be enforced.
  //
  // Does not sign in or sign out of Firebase.
  // ========================================================

  void invalidate() {
    _ensureAvailable();

    final auth = _auth;

    if (auth != null) {
      _uid = _normalizeUid(
        auth.currentUser?.uid,
      );
    }

    _generation++;

    _publishCurrentSession();
  }


  // ==========================================================
  // Explicit authentication transition protection.
  //
  // Invalidate the original session immediately.
  // Block new session captures until authentication completes.
  // ==========================================================

  Future<T> runAuthenticationTransition<T>(
      Future<T> Function() operation,
      ) async {
    _ensureAvailable();

    // Demo mode uses a stable synthetic identity.

    if (isMock) {
      return operation();
    }

    if (_isTransitioning) {
      throw const AuthSessionChangedException();
    }

    _isTransitioning = true;

    _generation++;

    _publishCurrentSession();

    try {
      return await operation();
    } finally {
      if (!_disposed) {
        _uid = _normalizeUid(
          _auth?.currentUser?.uid,
        );

        _generation++;

        _isTransitioning = false;

        _publishCurrentSession();
      }
    }
  }


  // ========================================================
  // Authentication stream callback.
  // ========================================================


  void _onAuthenticationChanged(User? user) {
    if (_disposed) {
      return;
    }

    final eventUid = _normalizeUid(user?.uid);

    final actualUid = _normalizeUid(
      _auth?.currentUser?.uid,
    );

    if (!_trackingHealthy) {
      _trackingHealthy = true;

      _uid = actualUid;

      _generation++;

      _publishCurrentSession();

      return;
    }

    // A delayed event may belong to an earlier
    // authentication transition.
    //
    // Invalidate conservatively without restoring
    // an outdated UID.

    if (eventUid != actualUid) {
      _uid = actualUid;

      _generation++;

      _publishCurrentSession();

      return;
    }

    _applyUid(actualUid);
  }


  // ========================================================
  // Authentication tracking failure.
  //
  // Fail closed rather than trusting an old session
  // when authentication tracking is unavailable.
  // ========================================================

  void _onTrackingUnavailable() {
    if (_disposed || !_trackingHealthy) {
      return;
    }

    _trackingHealthy = false;

    _generation++;

    _publishCurrentSession();
  }

  // ========================================================
  // Synchronous Firebase UID verification.
  //
  // Protects against a UID change that has already
  // occurred but whose stream event is still pending.
  // ========================================================

  void _synchronizeCurrentUser() {
    if (_disposed || isMock) {
      return;
    }

    final auth = _auth;

    if (auth == null) {
      return;
    }

    final actualUid = _normalizeUid(
      auth.currentUser?.uid,
    );

    _applyUid(actualUid);
  }

  // ========================================================
  // Apply a session identity transition.
  // ========================================================

  void _applyUid(String? nextUid) {
    if (_uid == nextUid) {
      return;
    }

    _uid = nextUid;

    _generation++;

    _publishCurrentSession();
  }

  // ========================================================
  // UID normalization.
  // ========================================================

  static String? _normalizeUid(String? uid) {
    if (uid == null || uid.trim().isEmpty) {
      return null;
    }

    return uid;
  }

  // ========================================================
  // Create an immutable snapshot.
  // ========================================================

  AuthSessionSnapshot _createSnapshot() {
    return AuthSessionSnapshot._(
      uid: _uid,
      generation: _generation,
      owner: _owner,
    );
  }

  // ========================================================
  // Publish a session transition.
  // ========================================================

  void _publishCurrentSession() {
    if (_disposed || _changesController.isClosed) {
      return;
    }

    _changesController.add(
      _createSnapshot(),
    );
  }

  // ========================================================
  // Lifecycle protection.
  // ========================================================

  void _ensureAvailable() {
    if (_disposed) {
      throw StateError(
        'AuthSessionService has been disposed.',
      );
    }
  }

  // ========================================================
  // Dispose the service and its Firebase subscription.
  //
  // Multiple dispose calls share the same future.
  // ========================================================

  Future<void> dispose() {
    return _disposeFuture ??= _disposeInternal();
  }

  Future<void> _disposeInternal() async {
    _disposed = true;

    _trackingHealthy = false;

    _generation++;

    try {
      await _authSubscription?.cancel();
    } finally {
      _authSubscription = null;

      await _changesController.close();
    }
  }
}
