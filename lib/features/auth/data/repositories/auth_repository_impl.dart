
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';

import '../../domain/failures/auth_failure.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remote;

  final AuthSessionService? authSessionService;

  AuthRepositoryImpl(
      this._remote, {
        this.authSessionService,
      });

  // ==========================================================
  // Sign in.
  // ==========================================================

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) {
    return _guard(
          () => _runAuthTransition(
            () => _remote.signIn(
          email: email,
          password: password,
        ),
      ),
    );
  }

  // ==========================================================
  // Sign up.
  // ==========================================================

  @override
  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
  }) {
    return _guard(
          () => _runAuthTransition(
            () => _remote.signUp(
          fullName: fullName,
          email: email,
          password: password,
        ),
      ),
    );
  }

  // ==========================================================
  // Central authentication transition protection.
  // ==========================================================

  Future<void> _runAuthTransition(
      Future<void> Function() action,
      ) async {
    final service = authSessionService;

    if (service == null) {
      await action();

      return;
    }

    await service.runAuthenticationTransition<void>(
      action,
    );
  }

  // ==========================================================
  // Authentication error mapping.
  // ==========================================================

  Future<void> _guard(
      Future<void> Function() action,
      ) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      debugPrint(
        'AUTH ERROR code: ${e.code}',
      );

      throw AuthFailure(
        _map(e.code),
      );
    } catch (e) {
      debugPrint(
        'AUTH UNKNOWN ERROR: ${e.runtimeType}',
      );

      throw const AuthFailure(
        AuthFailureType.unknown,
      );
    }
  }

  AuthFailureType _map(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'wrong-password':
      case 'user-not-found':
        return AuthFailureType.invalidCredentials;

      case 'invalid-email':
        return AuthFailureType.invalidEmail;

      case 'user-disabled':
        return AuthFailureType.userDisabled;

      case 'email-already-in-use':
        return AuthFailureType.emailAlreadyInUse;

      case 'weak-password':
        return AuthFailureType.weakPassword;

      case 'too-many-requests':
        return AuthFailureType.tooManyRequests;

      case 'network-request-failed':
        return AuthFailureType.network;

      case 'operation-not-allowed':
        return AuthFailureType.operationNotAllowed;

      default:
        return AuthFailureType.unknown;
    }
  }
}
