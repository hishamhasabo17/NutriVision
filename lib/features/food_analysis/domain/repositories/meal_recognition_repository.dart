import 'dart:typed_data';

import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/recognized_meal.dart';

abstract class MealRecognitionRepository {
  Future<RecognizedMeal> recognize({
    required AuthSessionSnapshot session,
    String? description,
    Uint8List? imageBytes,
    String languageCode = 'en',
  });
}
