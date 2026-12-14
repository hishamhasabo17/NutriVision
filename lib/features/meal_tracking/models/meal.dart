
import 'package:nutrivision/core/services/food_image_service.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';

class Meal {
  final String? id;
  final String type;
  final String icon;
  final String name;
  final String time;
  final int kcal;
  final double protein;
  final double carbs;
  final double fat;

  final String? imageUrl;
  final String? assetPath;
  final String? foodEmoji;
  final List<String> foodNames;
  final int itemCount;
  final List<int>? photoBytes;
  final bool isCommercialCover;

  const Meal({
    this.id,
    required this.type,
    required this.icon,
    required this.name,
    required this.time,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.imageUrl,
    this.assetPath,
    this.foodEmoji,
    this.foodNames = const [],
    this.itemCount = 0,
    this.isCommercialCover = false,
    this.photoBytes,
  });

  factory Meal.fromEntity(MealEntity entity) {
    final names = <String>[];
    final seenNames = <String>{};


    for (final item in entity.items) {
      final food = item.food;

      final name = FoodImageService.isCommercialFood(food)
          ? food.name.trim()
          : _normalizeFoodName(food.name);

      if (name.isNotEmpty &&
          seenNames.add(name.toLowerCase())) {
        names.add(name);
      }
    }

    MealFoodItemEntity? coverItem;

    // Prefer a valid remote food image.
    for (final item in entity.items) {
      if (_isValidImageUrl(item.food.imageUrl)) {
        coverItem = item;
        break;
      }
    }

    // Use only identity-aware local food images.
    if (coverItem == null) {
      for (final item in entity.items) {
        final asset = FoodImageService.assetForFood(
          item.food,
        );

        if (asset != null && asset.trim().isNotEmpty) {
          coverItem = item;
          break;
        }
      }
    }

    // Fall back to an actual food item.
    if (coverItem == null && entity.items.isNotEmpty) {
      coverItem = entity.items.first;
    }

    final coverFood = coverItem?.food;

    return Meal(
      id: entity.id,
      type: entity.mealType,
      icon: entity.emoji,
      name: entity.name,
      time: entity.timeLabel,
      photoBytes: entity.photoBytes,

      kcal: entity.totalCalories,
      protein: entity.exactTotalProtein,
      carbs: entity.exactTotalCarbs,
      fat: entity.exactTotalFat,

      imageUrl: coverFood != null &&
          _isValidImageUrl(coverFood.imageUrl)
          ? coverFood.imageUrl?.trim()
          : null,

      assetPath: coverFood == null
          ? null
          : FoodImageService.assetForFood(coverFood),

      foodEmoji: coverFood == null
          ? null
          : FoodImageService.emojiForFood(coverFood),

      isCommercialCover: coverFood != null &&
          FoodImageService.isCommercialFood(coverFood),

      foodNames: List<String>.unmodifiable(names),

      itemCount: entity.items.length,
    );
  }

  bool get hasFoodItems => itemCount > 0;

  String get displayName {
    if (foodNames.isEmpty) {
      return name;
    }

    return foodNames.join(' • ');
  }

  String get primaryFoodName {
    if (foodNames.isEmpty) {
      return name;
    }

    return foodNames.first;
  }

  int get additionalFoodCount {
    if (foodNames.length <= 1) {
      return 0;
    }

    return foodNames.length - 1;
  }

  String? get additionalFoodNames {
    if (foodNames.length <= 1) {
      return null;
    }

    return foodNames.skip(1).join(' • ');
  }

  String get displayEmoji {
    final value = foodEmoji?.trim();

    if (value != null && value.isNotEmpty) {
      return value;
    }

    if (hasFoodItems) {
      return '🍽️';
    }

    return icon.trim().isEmpty ? '🍽️' : icon;
  }

  String additionalFoodsLabel({
    required bool arabic,
  }) {
    final count = additionalFoodCount;

    if (count == 0) {
      return '';
    }

    if (arabic) {
      if (count == 1) return '+ صنف آخر';
      if (count == 2) return '+ صنفان آخران';

      if (count <= 10) {
        return '+ $count أصناف أخرى';
      }

      return '+ $count صنفًا آخر';
    }

    return count == 1
        ? '+1 more food'
        : '+$count more foods';
  }

  String itemCountLabel({
    required bool arabic,
  }) {
    if (arabic) {
      if (itemCount == 1) return 'صنف واحد';
      if (itemCount == 2) return 'صنفان';

      if (itemCount >= 3 && itemCount <= 10) {
        return '$itemCount أصناف';
      }

      return '$itemCount صنفًا';
    }

    return itemCount == 1
        ? '1 item'
        : '$itemCount items';
  }

  static bool _isValidImageUrl(String? value) {
    final url = value?.trim();

    if (url == null || url.isEmpty) {
      return false;
    }

    final uri = Uri.tryParse(url);

    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty;
  }

  static String _normalizeFoodName(String value) {
    final name = value
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');

    if (name.isEmpty) {
      return '';
    }

    const commonNames = <String, String>{
      'APPLE': 'Apple',
      'BANANA': 'Banana',
      'ORANGE': 'Orange',
      'MANGO': 'Mango',
      'RICE': 'Rice',
      'CHICKEN': 'Chicken',
      'CHICKEN BREAST': 'Chicken Breast',
      'TUNA': 'Tuna',
      'TUNA IN WATER': 'Tuna in Water',
      'PROTEIN OATMEAL': 'Protein Oatmeal',
      'OATMEAL': 'Oatmeal',
      'MILK': 'Milk',
      'EGGS': 'Eggs',
      'BREAD': 'Bread',
      'POTATO': 'Potato',
    };

    return commonNames[name] ?? name;
  }
}
