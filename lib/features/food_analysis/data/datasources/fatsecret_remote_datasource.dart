import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:nutrivision/core/services/auth_session_service.dart';

/// Live-only provider results. Do not serialize these into meals or favorites.
class FatSecretFood {
  const FatSecretFood({
    required this.id,
    required this.name,
    this.brand,
    this.imageUrl,
    this.nutrition,
  });

  final String id;
  final String name;
  final String? brand;
  final String? imageUrl;
  final FatSecretNutrition? nutrition;
}

class FatSecretNutrition {
  const FatSecretNutrition({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  // All values are normalized to 100 grams, never to 100 ml.
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
}

class FatSecretRequestException implements Exception {
  const FatSecretRequestException(this.code);
  final String code;
}

class FatSecretRemoteDataSource {
  FatSecretRemoteDataSource({
    required this.auth,
    required this.sessions,
  }) : _dio = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 40),
          followRedirects: false,
          headers: {'Accept': 'application/json'},
        ));

  final FirebaseAuth auth;
  final AuthSessionService sessions;
  final Dio _dio;

  static const _baseUrl =
      'https://nutrivision-api.iamahmedzz8.workers.dev/api/fatsecret/foods';

  Future<List<FatSecretFood>> search({
    required String query,
    int page = 0,
    CancelToken? cancelToken,
  }) async {
    final request = query.trim();
    if (request.isEmpty) return const [];
    if (request.length < 2 || request.length > 100 || page < 0 || page > 20) {
      throw const FatSecretRequestException('invalid_query');
    }

    return parse(await _request(
      'search', {'q': request, 'page': '$page'}, cancelToken,
    ));
  }

  Future<FatSecretFood> getFoodDetails({
    required String foodId,
    CancelToken? cancelToken,
  }) async {
    if (!RegExp(r'^[1-9][0-9]{0,18}$').hasMatch(foodId)) {
      throw const FatSecretRequestException('invalid_query');
    }
    return parseDetails(await _request(
      'details', {'food_id': foodId}, cancelToken,
    ), foodId: foodId);
  }

  static FatSecretFood parseDetails(Object? data, {required String foodId}) {
    if (data is! Map || data['food'] is! Map) {
      throw const FatSecretRequestException('invalid_response');
    }
    final food = data['food'] as Map;
    final name = _text(food['food_name']);
    if (_text(food['food_id']) != foodId || name == null) {
      throw const FatSecretRequestException('invalid_response');
    }
    return FatSecretFood(
      id: foodId,
      name: name,
      brand: _text(food['brand_name']),
      imageUrl: _image(food['food_images']),
      nutrition: _nutrition(food['servings']),
    );
  }

  Future<Object?> _request(
    String path, Map<String, String> parameters, CancelToken? cancelToken,
  ) async {
    try {
      final user = auth.currentUser;
      if (user == null) {
        throw const FatSecretRequestException('sign_in');
      }
      final session = sessions.capture();
      sessions.ensureCurrent(session);
      if (session.uid != user.uid) {
        throw const FatSecretRequestException('sign_in');
      }
      final token = await user.getIdToken();
      sessions.ensureCurrent(session);
      if (token == null || token.isEmpty) {
        throw const FatSecretRequestException('sign_in');
      }
      final response = await _dio.get<dynamic>(
        '$_baseUrl/$path',
        queryParameters: parameters,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
        cancelToken: cancelToken,
      );
      sessions.ensureCurrent(session);
      return response.data;
    } on FatSecretRequestException {
      rethrow;
    } on DioException catch (e) {
      // Never expose the raw request, headers, query or response body.
      if (CancelToken.isCancel(e)) {
        throw const FatSecretRequestException('cancelled');
      }
      final status = e.response?.statusCode;
      throw FatSecretRequestException(switch (status) {
        401 || 403 => 'access_denied',
        429 => 'rate_limit',
        502 || 503 || 504 => 'provider_unavailable',
        _ => 'network',
      });
    } on AuthSessionChangedException {
      throw const FatSecretRequestException('sign_in');
    } catch (_) {
      throw const FatSecretRequestException('invalid_response');
    }
  }

  static List<FatSecretFood> parse(Object? data) {
    if (data is! Map || data['foods_search'] is! Map) {
      throw const FatSecretRequestException('invalid_response');
    }
    final search = data['foods_search'] as Map;
    final results = search['results'];
    if (results == null && '${search['total_results']}' == '0') {
      return const [];
    }
    if (results is! Map) {
      throw const FatSecretRequestException('invalid_response');
    }
    final raw = results['food'];
    if (raw == null && '${search['total_results']}' == '0') {
      return const [];
    }
    if (raw is! List && raw is! Map) {
      throw const FatSecretRequestException('invalid_response');
    }
    final seen = <String>{};
    final foods = <FatSecretFood>[];
    for (final food in _maps(raw)) {
      final id = _text(food['food_id']);
      final name = _text(food['food_name']);
      if (id == null || !RegExp(r'^\d+$').hasMatch(id) || name == null ||
          !seen.add(id)) {
        continue;
      }
      foods.add(FatSecretFood(
        id: id,
        name: name,
        brand: _text(food['brand_name']),
        imageUrl: _image(food['food_images']),
        nutrition: _nutrition(food['servings']),
      ));
    }
    if (foods.isEmpty && _maps(raw).isNotEmpty) {
      throw const FatSecretRequestException('invalid_response');
    }
    return List<FatSecretFood>.unmodifiable(foods);
  }

  static List<Map> _maps(Object? value) => switch (value) {
        Map m => [m],
        List l => l.whereType<Map>().toList(),
        _ => const <Map>[],
      };

  static String? _text(Object? value) {
    if (value is! String && value is! int) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static double? _number(Object? value) {
    final n = value is num ? value.toDouble() : double.tryParse('$value');
    return n != null && n.isFinite && n >= 0 ? n : null;
  }

  static String? _image(Object? container) {
    if (container is! Map) return null;
    final candidates = <String>[];
    for (final image in _maps(container['food_image'])) {
      final url = _text(image['image_url']);
      if (url == null) continue;
      final uri = Uri.tryParse(url);
      // Only accept the image CDN documented by the provider.
      if (uri != null && uri.scheme == 'https' && uri.userInfo.isEmpty &&
          (uri.host == 'www.foodimagedb.com' || uri.host == 'foodimagedb.com')) {
        candidates.add(url);
      }
    }
    for (final candidate in candidates) {
      if (candidate.contains('_400x400.')) return candidate;
    }
    return candidates.isEmpty ? null : candidates.first;
  }

  static FatSecretNutrition? _nutrition(Object? container) {
    if (container is! Map) return null;
    FatSecretNutrition? fallback;
    for (final serving in _maps(container['serving'])) {
      if ('${serving['metric_serving_unit']}'.toLowerCase() != 'g') continue;
      final grams = _number(serving['metric_serving_amount']);
      final kcal = _number(serving['calories']);
      final protein = _number(serving['protein']);
      final carbs = _number(serving['carbohydrate']);
      final fat = _number(serving['fat']);
      if (grams == null || grams <= 0 || kcal == null || protein == null ||
          carbs == null || fat == null) {
        continue;
      }
      final scale = 100 / grams;
      final nutrition = FatSecretNutrition(
        calories: kcal * scale,
        protein: protein * scale,
        carbs: carbs * scale,
        fat: fat * scale,
      );
      if (!nutrition.calories.isFinite || !nutrition.protein.isFinite ||
          !nutrition.carbs.isFinite || !nutrition.fat.isFinite ||
          nutrition.protein + nutrition.carbs + nutrition.fat > 105) {
        continue;
      }
      if ((grams - 100).abs() < 0.001) return nutrition;
      fallback ??= nutrition;
    }
    return fallback;
  }

  void dispose() => _dio.close(force: true);
}
