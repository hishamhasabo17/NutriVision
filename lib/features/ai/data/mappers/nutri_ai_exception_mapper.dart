
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';

// ==========================================================
// Infrastructure exception classifier.
//
// Convert Firebase, Dio and transport exceptions into
// domain-level NutriAI failures.
//
// Never expose raw exception messages, response bodies,
// credentials, URLs or stack traces to the presentation.
// ==========================================================

class NutriAiExceptionMapper {
  const NutriAiExceptionMapper._();

  // ========================================================
  // Main exception classification entry point.
  // ========================================================

  static NutriAiFailure fromError(
      Object error, {
        required NutriAiOperation operation,
      }) {
    // ======================================================
    // Preserve existing typed failures.
    // ======================================================

    if (error is NutriAiFailure) {
      return error.forOperation(operation);
    }

    // ======================================================
    // Authentication session failures have precedence.
    // ======================================================

    if (error is AuthSessionChangedException ||
        error is AuthSessionRequiredException) {
      return NutriAiFailureMapper.fromError(
        error,
        operation: operation,
      );
    }

    // ======================================================
    // Firebase platform exceptions.
    // ======================================================

    if (error is FirebaseException) {
      return _fromFirebase(
        error,
        operation,
      );
    }

    // ======================================================
    // Dio transport and HTTP exceptions.
    // ======================================================

    if (error is DioException) {
      return _fromDio(
        error,
        operation,
      );
    }

    // ======================================================
    // Native timeout exceptions.
    // ======================================================

    if (error is TimeoutException) {
      return _failure(
        NutriAiFailureType.timeout,
        operation,
      );
    }

    // ======================================================
    // Native transport exceptions.
    // ======================================================

    if (error is SocketException) {
      return _failure(
        NutriAiFailureType.network,
        operation,
      );
    }

    // ======================================================
    // Secure transport failures.
    //
    // Do not encourage bypassing TLS validation or
    // repeatedly retrying invalid certificates.
    // ======================================================

    if (error is TlsException) {
      return _failure(
        NutriAiFailureType.unsupportedOperation,
        operation,
      );
    }

    // ======================================================
    // Generic HTTP transport exceptions.
    //
    // HttpException does not necessarily establish
    // that the device is offline.
    // ======================================================

    if (error is HttpException) {
      return _storageOrUnknown(operation);
    }

    // ======================================================
    // Delegate ordinary domain exceptions to the existing
    // domain-level classifier.
    // ======================================================

    return NutriAiFailureMapper.fromError(
      error,
      operation: operation,
    );
  }

  // ========================================================
  // Firebase exception classification.
  //
  // Classify structured error codes instead of examining
  // the human-readable exception message.
  // ========================================================

  static NutriAiFailure _fromFirebase(
      FirebaseException error,
      NutriAiOperation operation,
      ) {
    final code = error.code
        .trim()
        .toLowerCase();

    final plugin = error.plugin
        .trim()
        .toLowerCase();

    final isFirestore =
        plugin == 'cloud_firestore';

    final isFirebaseAuth =
        plugin == 'firebase_auth';

    switch (code) {
    // ====================================================
    // Temporary network or service availability issues.
    // ====================================================

      case 'network-request-failed':
      case 'network-error':
      case 'unavailable':
        return _failure(
          NutriAiFailureType.network,
          operation,
        );

    // ====================================================
    // Request deadlines.
    // ====================================================

      case 'deadline-exceeded':
      case 'timeout':
      case 'request-timeout':
        return _failure(
          NutriAiFailureType.timeout,
          operation,
        );

    // ====================================================
    // Authentication credentials rejected by Firestore.
    //
    // Do not assume that every Firebase service's
    // unauthenticated response belongs to Firebase Auth.
    // ====================================================

      case 'unauthenticated':
        if (isFirestore || isFirebaseAuth) {
          return _failure(
            NutriAiFailureType.authenticationRequired,
            operation,
          );
        }

        return _failure(
          NutriAiFailureType.unsupportedOperation,
          operation,
        );

    // ====================================================
    // Explicit Firebase Auth credential failures.
    // ====================================================

      case 'user-token-expired':
      case 'invalid-user-token':
      case 'user-disabled':
        if (isFirebaseAuth) {
          return _failure(
            NutriAiFailureType.authenticationRequired,
            operation,
          );
        }

        return _storageOrUnknown(operation);

    // ====================================================
    // Access denied or disabled service.
    //
    // Permission denial is not proof that the
    // authentication session has changed.
    // ====================================================

      case 'permission-denied':
      case 'operation-not-allowed':
      case 'unimplemented':
      case 'api-not-enabled':
        return _failure(
          NutriAiFailureType.unsupportedOperation,
          operation,
        );

    // ====================================================
    // Request validation.
    //
    // Infrastructure invalid-argument failures do not
    // always originate from user-provided input.
    // ====================================================

      case 'invalid-argument':
      case 'out-of-range':
        if (operation.isPersistenceOperation) {
          return _failure(
            NutriAiFailureType.persistence,
            operation,
          );
        }

        return _failure(
          NutriAiFailureType.invalidResponse,
          operation,
        );

    // ====================================================
    // Transaction conflicts and storage state errors.
    // ====================================================

      case 'aborted':
      case 'already-exists':
        return _storageOrUnknown(operation);

    // ====================================================
    // Failed preconditions may indicate missing indexes,
    // configuration problems or invalid storage state.
    // ====================================================

      case 'failed-precondition':
        if (operation.isPersistenceOperation) {
          return _failure(
            NutriAiFailureType.persistence,
            operation,
          );
        }

        return _failure(
          NutriAiFailureType.unsupportedOperation,
          operation,
        );

    // ====================================================
    // Invalid or corrupted stored data.
    // ====================================================

      case 'data-loss':
        return _invalidResponseOrPersistence(
          operation,
        );

    // ====================================================
    // Missing requested backend resources.
    //
    // Do not classify a missing resource as
    // noAlternatives without explicit domain evidence.
    // ====================================================

      case 'not-found':
        return _invalidResponseOrPersistence(
          operation,
        );

    // ====================================================
    // Quota, rate limits and resource exhaustion.
    //
    // Do not automatically classify quota exhaustion
    // as an internet connection problem.
    // ====================================================

      case 'resource-exhausted':
      case 'quota-exceeded':
      case 'too-many-requests':
        return _failure(
          NutriAiFailureType.unsupportedOperation,
          operation,
        );

    // ====================================================
    // Internal service failures and cancellation.
    //
    // A cancelled response does not prove that
    // the backend rejected an earlier write.
    // ====================================================

      case 'cancelled':
      case 'canceled':
      case 'internal':
      case 'internal-error':
      case 'unknown':
        return _storageOrUnknown(operation);

      default:
        return _storageOrUnknown(operation);
    }
  }

  // ========================================================
  // Dio exception classification.
  // ========================================================

  static NutriAiFailure _fromDio(
      DioException error,
      NutriAiOperation operation,
      ) {
    final cause = error.error;

    // Preserve explicitly typed underlying failures.

    if (cause is NutriAiFailure ||
        cause is AuthSessionChangedException ||
        cause is AuthSessionRequiredException) {
      return fromError(
        cause!,
        operation: operation,
      );
    }

    switch (error.type) {
    // ====================================================
    // Connection, request and response deadlines.
    // ====================================================
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return _failure(
          NutriAiFailureType.timeout,
          operation,
        );


    // ====================================================
    // Transport connection failures.
    // ====================================================

      case DioExceptionType.connectionError:
        if (cause is TlsException) {
          return _failure(
            NutriAiFailureType.unsupportedOperation,
            operation,
          );
        }

        return _failure(
          NutriAiFailureType.network,
          operation,
        );

    // ====================================================
    // Invalid TLS certificates.
    // ====================================================

      case DioExceptionType.badCertificate:
        return _failure(
          NutriAiFailureType.unsupportedOperation,
          operation,
        );

    // ====================================================
    // HTTP response failures.
    // ====================================================

      case DioExceptionType.badResponse:
        return _fromHttpStatus(
          error.response?.statusCode,
          operation,
        );

    // ====================================================
    // Request cancellation.
    // ====================================================

      case DioExceptionType.cancel:
        if (operation.isPersistenceOperation) {
          return _failure(
            NutriAiFailureType.persistence,
            operation,
          );
        }

        return _failure(
          NutriAiFailureType.unsupportedOperation,
          operation,
        );

    // ====================================================
    // Inspect recognized underlying exception types.
    //
    // Never inspect the exception's raw message.
    // ====================================================

      case DioExceptionType.unknown:
        if (cause is TimeoutException) {
          return _failure(
            NutriAiFailureType.timeout,
            operation,
          );
        }

        if (cause is SocketException) {
          return _failure(
            NutriAiFailureType.network,
            operation,
          );
        }

        if (cause is TlsException) {
          return _failure(
            NutriAiFailureType.unsupportedOperation,
            operation,
          );
        }

        if (cause is FormatException) {
          return _invalidResponseOrPersistence(
            operation,
          );
        }

        if (cause is FirebaseException) {
          return _fromFirebase(
            cause,
            operation,
          );
        }

        return _storageOrUnknown(operation);
    }
  }

  // ========================================================
  // HTTP status classification.
  //
  // HTTP credentials may belong to a third-party API.
  // A 401 response must not automatically invalidate
  // the current Firebase authentication session.
  // ========================================================

  static NutriAiFailure _fromHttpStatus(
      int? statusCode,
      NutriAiOperation operation,
      ) {
    switch (statusCode) {
    // ====================================================
    // Request timeout and gateway timeout.
    // ====================================================

      case 408:
      case 504:
        return _failure(
          NutriAiFailureType.timeout,
          operation,
        );

    // ====================================================
    // API authorization and access restrictions.
    // ====================================================

      case 401:
      case 403:
      case 405:
      case 501:
        return _failure(
          NutriAiFailureType.unsupportedOperation,
          operation,
        );

    // ====================================================
    // Rate limiting.
    //
    // Avoid immediate automatic retry loops.
    // ====================================================

      case 429:
        return _failure(
          NutriAiFailureType.unsupportedOperation,
          operation,
        );

    // ====================================================
    // Invalid requests or unexpected response resources.
    // ====================================================

      case 400:
      case 404:
      case 413:
      case 415:
      case 422:
        return _invalidResponseOrPersistence(
          operation,
        );

    // ====================================================
    // Conflicts and failed preconditions.
    // ====================================================

      case 409:
      case 412:
        return _storageOrUnknown(operation);

    // ====================================================
    // Temporary gateway or service unavailability.
    // ====================================================

      case 502:
      case 503:
        return _failure(
          NutriAiFailureType.network,
          operation,
        );

      default:
        if (statusCode != null &&
            statusCode >= 500 &&
            statusCode <= 599) {
          return _storageOrUnknown(operation);
        }

        return _storageOrUnknown(operation);
    }
  }

  // ========================================================
  // Invalid response classification.
  //
  // Storage-related response failures require
  // storage-aware recovery.
  // ========================================================

  static NutriAiFailure _invalidResponseOrPersistence(
      NutriAiOperation operation,
      ) {
    return _failure(
      operation.isStorageOperation
          ? NutriAiFailureType.persistence
          : NutriAiFailureType.invalidResponse,
      operation,
    );
  }

  // ========================================================
  // Safe fallback classification.
  // ========================================================

  static NutriAiFailure _storageOrUnknown(
      NutriAiOperation operation,
      ) {
    return _failure(
      operation.isStorageOperation
          ? NutriAiFailureType.persistence
          : NutriAiFailureType.unknown,
      operation,
    );
  }

  // ========================================================
  // Central failure construction.
  // ========================================================

  static NutriAiFailure _failure(
      NutriAiFailureType type,
      NutriAiOperation operation,
      ) {
    return NutriAiFailure(
      type: type,
      operation: operation,
    );
  }

  // ========================================================
  // Identify structured session failures.
  //
  // The caller must still independently verify
  // its original AuthSessionSnapshot.
  // ========================================================

  static bool isSessionFailure(
      Object error,
      ) {
    final failure = fromError(
      error,
      operation: NutriAiOperation.authentication,
    );

    return failure.invalidatesSession;
  }
}
