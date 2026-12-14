
import 'package:flutter/material.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/services/food_image_service.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/food_image_widget.dart';

import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/get_meal_details_usecase.dart';

class MealFavoriteImage extends StatefulWidget {
  final String mealId;

  const MealFavoriteImage({
    super.key,
    required this.mealId,
  });

  @override
  State<MealFavoriteImage> createState() =>
      _MealFavoriteImageState();
}

class _MealFavoriteImageState
    extends State<MealFavoriteImage> {
  Future<MealEntity?>? _mealFuture;

  Stream<MealEntity>? _mealStream;

  MealSessionGuard? _sessionGuard;

  String? _session;

  @override
  void initState() {
    super.initState();

    _initializeMealImage();
  }

  @override
  void didUpdateWidget(
      covariant MealFavoriteImage oldWidget,
      ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.mealId != widget.mealId) {
      _initializeMealImage();
    }
  }

  // ==========================================================
  // Load the original meal identity.
  // ==========================================================

  void _initializeMealImage() {
    _mealFuture = null;
    _mealStream = null;
    _sessionGuard = null;
    _session = null;

    if (widget.mealId.trim().isEmpty ||
        !sl.isRegistered<GetMealDetailsUseCase>()) {
      return;
    }

    try {
      if (sl.isRegistered<MealRepository>()) {
        final repository = sl<MealRepository>();

        if (repository is MealSessionGuard) {
          _sessionGuard =
          repository as MealSessionGuard;

          _session =
              _sessionGuard?.captureSession();

          _sessionGuard?.ensureSession(
            _session,
          );
        }
      }

      final useCase = sl<GetMealDetailsUseCase>();

      final mealId = widget.mealId;

      _mealFuture = _loadMeal(
        useCase,
        mealId,
        _sessionGuard,
        _session,
      );

      _mealStream = useCase.watch(mealId);
    } catch (_) {
      _mealFuture = null;
      _mealStream = null;
    }
  }

  Future<MealEntity?> _loadMeal(
      GetMealDetailsUseCase useCase,
      String mealId,
      MealSessionGuard? guard,
      String? session,
      ) async {
    try {
      guard?.ensureSession(session);

      final meal = await useCase(mealId);

      guard?.ensureSession(session);

      if (meal?.id != mealId) {
        return null;
      }

      return meal;
    } catch (_) {
      return null;
    }
  }

  bool _hasValidSession() {
    try {
      _sessionGuard?.ensureSession(
        _session,
      );

      return true;
    } catch (_) {
      return false;
    }
  }

  // ==========================================================
  // Neutral fallback.
  // ==========================================================

  Widget _fallback(BuildContext context) {
    return FoodImageWidget(
      emoji: '🍽️',
      width: 54,
      height: 54,
      borderRadius: 14,
      emojiSize: 30,
      backgroundColor:
      context.nutriIconTint,
    );
  }

  // ==========================================================
  // Resolve the primary food image.
  // ==========================================================

  Widget _buildMealImage(
      BuildContext context,
      MealEntity? meal,
      ) {
    if (!_hasValidSession() ||
        meal == null ||
        meal.id != widget.mealId ||
        meal.items.isEmpty) {
      return _fallback(context);
    }

    // Match the primary food presentation.
    // The first recorded food represents the meal.

    final food = meal.items.first.food;

    final isCommercial =
    FoodImageService.isCommercialFood(food);

    return FoodImageWidget(
      imageUrl: food.imageUrl,

      assetPath:
      FoodImageService.assetForFood(food),

      emoji:
      FoodImageService.emojiForFood(food),

      width: 54,
      height: 54,
      borderRadius: 14,
      emojiSize: 30,

      fit: isCommercial
          ? BoxFit.contain
          : BoxFit.cover,

      backgroundColor:
      context.nutriIconTint,
    );
  }

  // ==========================================================
  // Build.
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    if (!_hasValidSession() ||
        _mealFuture == null) {
      return _fallback(context);
    }

    return FutureBuilder<MealEntity?>(
      key: ValueKey(widget.mealId),

      future: _mealFuture,

      builder: (context, initialSnapshot) {
        return StreamBuilder<MealEntity>(
          key: ValueKey(
            'meal_image_${widget.mealId}',
          ),

          stream: _mealStream,

          builder: (context, liveSnapshot) {
            if (liveSnapshot.hasError ||
                !_hasValidSession()) {
              return _fallback(context);
            }

            final meal =
                liveSnapshot.data ??
                    initialSnapshot.data;

            return _buildMealImage(
              context,
              meal,
            );
          },
        );
      },
    );
  }
}
