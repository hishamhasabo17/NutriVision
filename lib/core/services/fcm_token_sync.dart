import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:nutrivision/core/services/auth_session_service.dart';
import 'prefs_service.dart';
import 'push_notifications.dart';

class FcmTokenSync with WidgetsBindingObserver {
  FcmTokenSync._();

  static final instance = FcmTokenSync._();

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  bool _started = false;
  bool _requestingPermission = false;
  Future<void>? _signOutOperation;
  Future<void>? _tokenDeletion;
  int _revision = 0;
  String? _attemptedToken;
  String? _savedToken;

  void start() {
    if (_started || kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _started = true;
    WidgetsBinding.instance.addObserver(this);

    _auth.authStateChanges().listen((user) {
      _revision++;
      _attemptedToken = null;
      _savedToken = null;
      if (user != null) {
        unawaited(_sync(user));
      } else if (PrefsService.fcmTokenOwner != null) {
        unawaited(_ignoreFailure(_deleteToken));
      }
    }, onError: _reportFailure);

    // The Firestore field and Firebase Console tests use registration tokens.
    // ignore: deprecated_member_use
    _messaging.onTokenRefresh.listen((_) {
      final user = _auth.currentUser;
      if (user != null) unawaited(_sync(user));
    }, onError: _reportFailure);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final user = _auth.currentUser;
    if (user != null) {
      unawaited(_sync(user));
    } else if (user == null && PrefsService.fcmTokenOwner != null) {
      unawaited(_ignoreFailure(_deleteToken));
    }
  }

  Future<void> _sync(User user) async {
    if (_signOutOperation != null) return;
    final revision = ++_revision;
    unawaited(_requestPermission());
    try {
      await _tokenDeletion;
      if (!_isCurrent(user, revision)) return;
      final owner = PrefsService.fcmTokenOwner;
      if (owner != null && owner != user.uid) {
        await _deleteToken();
      }
      if (!_isCurrent(user, revision)) return;

      // Read the current token so a delayed refresh event cannot restore a
      // token invalidated during an account switch.
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      if (token == null || token.isEmpty || !_isCurrent(user, revision)) return;
      if (token == _savedToken && token == _attemptedToken) return;

      if (PrefsService.fcmTokenOwner != user.uid) {
        await PrefsService.setFcmTokenOwner(user.uid);
      }
      if (!_isCurrent(user, revision)) return;
      _attemptedToken = token;
      await _userDocument(user.uid).set({
        'uid': user.uid,
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (_isCurrent(user, revision)) _savedToken = token;
    } catch (error) {
      _reportFailure(error);
    }
  }

  bool _isCurrent(User user, int revision) =>
      revision == _revision &&
      _auth.currentUser?.uid == user.uid &&
      _signOutOperation == null;

  Future<void> _requestPermission() async {
    if (_requestingPermission || PrefsService.requestedPushPermission) return;
    _requestingPermission = true;
    try {
      await _messaging.requestPermission();
      await PrefsService.markPushPermissionRequested();
    } catch (error) {
      _reportFailure(error);
    } finally {
      _requestingPermission = false;
    }
  }


  Future<void> signOut(
      FirebaseAuth auth, {
        AuthSessionService? authSessionService,
      }) {
    return _signOutOperation ??=
        _runSignOutTransition(
          auth,
          authSessionService,
        ).whenComplete(() {
          _signOutOperation = null;

          final user = auth.currentUser;

          if (_started && user != null) {
            unawaited(_sync(user));
          }
        });
  }

  // ==========================================================
  // Protect the complete logout operation, including
  // notification token cleanup before Firebase sign-out.
  // ==========================================================

  Future<void> _runSignOutTransition(
      FirebaseAuth auth,
      AuthSessionService? service,
      ) async {
    Future<void> operation() async {
      if (!_started) {
        await auth.signOut();

        return;
      }

      await _signOut(auth);
    }

    if (service == null) {
      await operation();

      return;
    }

    await service.runAuthenticationTransition<void>(
      operation,
    );
  }


  Future<void> _signOut(FirebaseAuth auth) async {
    _revision++;
    final user = auth.currentUser;
    if (user != null && PrefsService.fcmTokenOwner == user.uid) {
      final tokens = {?_attemptedToken, ?_savedToken};
      if (tokens.isEmpty) {
        // A restored session may be signed out before its first sync finishes.
        await _ignoreFailure(() async {
          // ignore: deprecated_member_use
          final token = await _messaging.getToken().timeout(
            const Duration(seconds: 1),
          );
          if (token != null) tokens.add(token);
        });
      }
      await Future.wait([
        if (tokens.isNotEmpty)
          _ignoreFailure(() => _removeTokens(user.uid, tokens)),
        _ignoreFailure(_deleteToken),
      ]).timeout(const Duration(seconds: 3), onTimeout: () => <void>[]);
    }
    await auth.signOut();
    await PushNotifications.instance.clearAccountNotifications();
  }

  Future<void> _deleteToken() =>
      _tokenDeletion ??= _deleteDeviceToken().whenComplete(() {
        _tokenDeletion = null;
      });

  Future<void> _deleteDeviceToken() async {
    // ignore: deprecated_member_use
    await _messaging.deleteToken();
    await PrefsService.setFcmTokenOwner(null);
  }

  Future<void> _removeTokens(String uid, Set<String> tokens) {
    final document = _userDocument(uid);
    return FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(document);
      // A different device may have registered after this device did.
      if (!tokens.contains(snapshot.data()?['fcmToken'])) return;
      transaction.update(document, {
        'fcmToken': FieldValue.delete(),
        'fcmTokenUpdatedAt': FieldValue.delete(),
      });
    });
  }

  DocumentReference<Map<String, dynamic>> _userDocument(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  Future<void> _ignoreFailure(Future<void> Function() operation) async {
    try {
      await operation();
    } catch (error) {
      _reportFailure(error);
    }
  }

  void _reportFailure(Object error) {
    debugPrint('FCM token sync failed (${error.runtimeType}).');
  }
}
