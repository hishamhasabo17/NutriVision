import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/services/auth_session_service.dart';

class FatSecretDebugButton extends StatefulWidget {
  const FatSecretDebugButton({super.key});

  @override
  State<FatSecretDebugButton> createState() =>
      _FatSecretDebugButtonState();
}

class _FatSecretDebugButtonState
    extends State<FatSecretDebugButton> {
  static const _endpoint =
      'https://nutrivision-api.iamahmedzz8.workers.dev'
      '/api/fatsecret/foods/search';

  bool _loading = false;

  Future<void> _testConnection() async {
    if (!kDebugMode || _loading) {
      return;
    }

    setState(() => _loading = true);

    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 40),
        followRedirects: false,
      ),
    );

    var message = 'FatSecret test failed.';

    try {
      final auth = FirebaseAuth.instance;
      final user = auth.currentUser;

      if (user == null) {
        message = 'Sign in before testing.';
        return;
      }

      final sessionService = sl<AuthSessionService>();
      final session = sessionService.capture();

      sessionService.ensureCurrent(session);

      if (session.uid != user.uid) {
        message = 'Authentication session mismatch.';
        return;
      }

      final token = await user.getIdToken(true);

      sessionService.ensureCurrent(session);

      if (token == null || token.isEmpty) {
        message = 'Firebase token unavailable.';
        return;
      }

      final response = await dio.get<dynamic>(
        _endpoint,
        queryParameters: {
          'q': 'chicken',
          'page': '0',
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
          validateStatus: (status) =>
          status != null,
        ),
      );

      sessionService.ensureCurrent(session);

      final status = response.statusCode;
      final data = response.data;

      if (status != 200) {
        message = 'FatSecret request failed.\nHTTP: $status';
        return;
      }

      if (data is! Map) {
        message = 'Invalid response structure.';
        return;
      }

      final search = data['foods_search'];

      if (search is! Map) {
        message = 'Missing foods_search.';
        return;
      }

      final results = search['results'];

      final rawFoods =
      results is Map ? results['food'] : null;

      final List<dynamic> foods = rawFoods is List
          ? rawFoods
          : rawFoods is Map
          ? [rawFoods]
          : [];

      var foodsWithImages = 0;

      for (final food in foods) {
        if (food is! Map) {
          continue;
        }

        final container = food['food_images'];

        if (container is! Map) {
          continue;
        }

        final rawImages = container['food_image'];

        final images = rawImages is List
            ? rawImages
            : rawImages is Map
            ? [rawImages]
            : <dynamic>[];

        final hasImage = images.any((image) {
          if (image is! Map) {
            return false;
          }

          final value = image['image_url'];

          if (value is! String) {
            return false;
          }

          final uri = Uri.tryParse(value);

          return uri != null &&
              uri.scheme == 'https' &&
              uri.host.isNotEmpty &&
              uri.userInfo.isEmpty;
        });

        if (hasImage) {
          foodsWithImages++;
        }
      }

      message = 'FatSecret API connected!\n'
          'HTTP: $status\n'
          'Foods returned: ${foods.length}\n'
          'Foods with image URLs: $foodsWithImages';

    } on DioException catch (error) {
      message = 'Network error: ${error.type.name}';
    } catch (error) {
      message = 'Test failed: ${error.runtimeType}';
    } finally {
      dio.close(force: true);

      debugPrint('[FatSecret Test] $message');

      if (mounted) {
        setState(() => _loading = false);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 12),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _loading ? null : _testConnection,
        icon: _loading
            ? const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
          ),
        )
            : const Icon(Icons.api_rounded),
        label: Text(
          _loading
              ? 'Testing FatSecret...'
              : 'Test FatSecret API',
        ),
      ),
    );
  }
}
