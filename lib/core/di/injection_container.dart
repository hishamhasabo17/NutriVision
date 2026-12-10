
import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:nutrivision/core/network/api_client_factory.dart';
import 'package:nutrivision/core/network/api_endpoints.dart';
import 'package:nutrivision/core/network/dio_client.dart';
import 'package:nutrivision/core/network/network_info.dart';
import 'package:nutrivision/core/services/prefs_service.dart';
import 'package:nutrivision/core/services/token_storage_service.dart';

import 'package:nutrivision/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:nutrivision/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:nutrivision/features/auth/domain/repositories/auth_repository.dart';
import 'package:nutrivision/features/auth/presentation/cubit/auth_cubit.dart';

import 'package:nutrivision/features/profile/data/profile_repository.dart';

import 'package:nutrivision/features/home/presentation/cubit/home_adapters.dart';
import 'package:nutrivision/features/home/presentation/cubit/home_cubit.dart';

import 'package:nutrivision/features/favorites/data/datasources/favorites_local_datasource.dart';
import 'package:nutrivision/features/favorites/data/datasources/favorites_remote_datasource.dart';
import 'package:nutrivision/features/favorites/data/repositories/favorites_repository_impl.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/get_favorites_usecase.dart';
import 'package:nutrivision/features/favorites/domain/usecases/toggle_favorite_usecase.dart';
import 'package:nutrivision/features/favorites/presentation/cubit/favorites_cubit.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/usda_remote_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/open_food_facts_remote_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/featured_foods_local_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/manual_food_local_datasource.dart';

import 'package:nutrivision/features/food_analysis/data/services/featured_foods_service.dart';

import 'package:nutrivision/features/food_analysis/data/repositories/food_repository_impl.dart';
import 'package:nutrivision/features/food_analysis/data/repositories/manual_food_repository_impl.dart';

import 'package:nutrivision/features/food_analysis/domain/repositories/food_repository.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/manual_food_repository.dart';

import 'package:nutrivision/features/food_analysis/domain/usecases/get_food_details_usecase.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/search_foods_usecase.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/get_food_by_barcode_usecase.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/save_manual_food_usecase.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/get_manual_foods_usecase.dart';

import 'package:nutrivision/features/food_analysis/presentation/cubit/food_details_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/search_food_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/barcode_lookup_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/manual_food_cubit.dart';

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/datasources/meal_firestore_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/repositories/meal_repository_impl.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/get_meal_details_usecase.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/update_meal_usecase.dart';
import 'package:nutrivision/features/meal_tracking/presentation/cubit/meal_details_cubit.dart';

import 'package:nutrivision/features/recommendations/data/datasources/recipe_mock_datasource.dart';
import 'package:nutrivision/features/recommendations/data/repositories/recipe_repository_impl.dart';
import 'package:nutrivision/features/recommendations/domain/repositories/recipe_repository.dart';
import 'package:nutrivision/features/recommendations/domain/usecases/get_recipe_details_usecase.dart';
import 'package:nutrivision/features/recommendations/presentation/cubit/recipe_details_cubit.dart';

import 'package:nutrivision/features/ai/data/datasources/ai_demo_datasource.dart';
import 'package:nutrivision/features/ai/data/datasources/ai_datasource.dart';
import 'package:nutrivision/features/ai/data/datasources/ai_firebase_datasource.dart';
import 'package:nutrivision/features/ai/data/datasources/meal_plan_remote_datasource.dart';
import 'package:nutrivision/features/ai/data/repositories/ai_repository_impl.dart';
import 'package:nutrivision/features/ai/data/repositories/meal_plan_repository_impl.dart';
import 'package:nutrivision/features/ai/domain/repositories/ai_repository.dart';
import 'package:nutrivision/features/ai/domain/repositories/meal_plan_repository.dart';
import 'package:nutrivision/features/ai/presentation/cubit/nutri_ai_cubit.dart';

import 'package:nutrivision/features/personalization/data/datasources/personalization_remote_data_source.dart';
import 'package:nutrivision/features/personalization/data/repositories/personalization_repository_impl.dart';
import 'package:nutrivision/features/personalization/domain/repositories/personalization_repository.dart';
import 'package:nutrivision/features/personalization/domain/usecases/get_personalization.dart';
import 'package:nutrivision/features/personalization/domain/usecases/save_personalization.dart';
import 'package:nutrivision/features/personalization/presentation/cubit/personalization_cubit.dart';

import 'package:nutrivision/features/goals/cubit/goals_cubit.dart';
import 'package:nutrivision/features/goals/data/datasources/goals_remote_data_source.dart';
import 'package:nutrivision/features/goals/data/repositories/goals_repository_impl.dart';
import 'package:nutrivision/features/goals/domain/repositories/goals_repository.dart';
import 'package:nutrivision/features/goals/domain/usecases/get_goals_usecase.dart';
import 'package:nutrivision/features/goals/domain/usecases/save_goals_usecase.dart';
import 'package:nutrivision/features/goals/domain/usecases/ensure_user_goals_usecase.dart';
import 'package:nutrivision/features/goals/domain/services/nutrition_goals_calculator.dart';

import 'package:nutrivision/features/meal_history/cubit/history_cubit.dart';
import 'package:nutrivision/features/progress/cubit/progress_cubit.dart';

import 'package:nutrivision/features/weight/cubit/weight_cubit.dart';
import 'package:nutrivision/features/weight/data/datasources/weight_remote_data_source.dart';
import 'package:nutrivision/features/weight/data/repositories/weight_repository_impl.dart';
import 'package:nutrivision/features/weight/domain/repositories/weight_repository.dart';
import 'package:nutrivision/features/weight/domain/usecases/add_weight_log_usecase.dart';
import 'package:nutrivision/features/weight/domain/usecases/get_weight_logs_usecase.dart';

final GetIt sl = GetIt.instance;

Future<void> initServiceLocator({
  bool useMockFoodData = false,
}) async {
  // ==============================
  // Firebase
  // ==============================

  sl.registerLazySingleton<FirebaseAuth>(
        () => FirebaseAuth.instance,
  );

  sl.registerLazySingleton<FirebaseFirestore>(
        () => FirebaseFirestore.instance,
  );

  // ==============================
  // Authentication
  // ==============================

  sl.registerLazySingleton<AuthRemoteDataSource>(
        () => AuthRemoteDataSourceImpl(
      firebaseAuth: sl<FirebaseAuth>(),
    ),
  );

  sl.registerLazySingleton<AuthRepository>(
        () => AuthRepositoryImpl(
      sl<AuthRemoteDataSource>(),
    ),
  );

  sl.registerFactory<AuthCubit>(
        () => AuthCubit(
      sl<AuthRepository>(),
    ),
  );

  // ==============================
  // Profile
  // ==============================

  sl.registerLazySingleton<ProfileRepository>(
        () => ProfileRepository(
      auth: sl<FirebaseAuth>(),
      firestore: sl<FirebaseFirestore>(),
    ),
  );

  // ==============================
  // Local Storage
  // ==============================

  final sharedPreferences =
  await SharedPreferences.getInstance();

  sl.registerSingleton<SharedPreferences>(
    sharedPreferences,
  );

  await PrefsService.init(
    preferences: sl<SharedPreferences>(),
  );

  sl.registerLazySingleton<FlutterSecureStorage>(
        () => const FlutterSecureStorage(
      aOptions: AndroidOptions(
        resetOnError: true,
      ),

      iOptions: IOSOptions(
        accessibility:
        KeychainAccessibility.first_unlock,
      ),
    ),
  );

  sl.registerLazySingleton<TokenStorageService>(
        () => TokenStorageService(
      secureStorage: sl<FlutterSecureStorage>(),
    ),
  );

  // ==============================
  // Networking
  // ==============================

  sl.registerLazySingleton<NetworkInfo>(
        () => NetworkInfoImpl(),
  );

  // Default Dio Client.

  sl.registerLazySingleton<Dio>(
        () => Dio(
      BaseOptions(
        connectTimeout: ApiEndpoints.connectTimeout,
        receiveTimeout: ApiEndpoints.receiveTimeout,
        sendTimeout: ApiEndpoints.sendTimeout,

        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },

        responseType: ResponseType.json,
      ),
    ),
  );

  sl.registerLazySingleton<DioClient>(
        () => DioClient(
      sl<Dio>(),
    ),
  );

  // ==============================
  // USDA FoodData Central
  // ==============================

  sl.registerLazySingleton<Dio>(
        () => ApiClientFactory.create(
      baseUrl: ApiEndpoints.usdaBaseUrl,
    ),

    instanceName: ApiEndpoints.usdaClient,
  );

  sl.registerLazySingleton<DioClient>(
        () => DioClient(
      sl<Dio>(
        instanceName: ApiEndpoints.usdaClient,
      ),
    ),

    instanceName: ApiEndpoints.usdaClient,
  );

  // ==============================
  // Open Food Facts
  // ==============================

  sl.registerLazySingleton<Dio>(
        () => ApiClientFactory.create(
      baseUrl: ApiEndpoints.openFoodFactsBaseUrl,

      headers: {
        'User-Agent': 'NutriVision/1.0 (Android)',
      },
    ),

    instanceName: ApiEndpoints.openFoodFactsClient,
  );

  sl.registerLazySingleton<DioClient>(
        () => DioClient(
      sl<Dio>(
        instanceName: ApiEndpoints.openFoodFactsClient,
      ),
    ),

    instanceName: ApiEndpoints.openFoodFactsClient,
  );

  // ==============================
  // Data Sources
  // ==============================

  sl.registerLazySingleton<FoodMockDataSource>(
        () => FoodMockDataSource(),
  );

  sl.registerLazySingleton<UsdaRemoteDataSource>(
        () => UsdaRemoteDataSource(
      client: sl<DioClient>(
        instanceName: ApiEndpoints.usdaClient,
      ),
    ),
  );

  sl.registerLazySingleton<OpenFoodFactsRemoteDataSource>(
        () => OpenFoodFactsRemoteDataSource(
      client: sl<DioClient>(
        instanceName: ApiEndpoints.openFoodFactsClient,
      ),
    ),
  );

  // Featured foods local cache.

  sl.registerLazySingleton<FeaturedFoodsLocalDataSource>(
        () => FeaturedFoodsLocalDataSource(
      preferences: sl<SharedPreferences>(),
    ),
  );

  // Manual foods user-scoped local storage.

  sl.registerLazySingleton<ManualFoodLocalDataSource>(
        () => ManualFoodLocalDataSource(
      preferences: sl<SharedPreferences>(),
    ),
  );

  sl.registerLazySingleton<FavoritesLocalDataSource>(
        () => FavoritesLocalDataSource(
      preferences: sl<SharedPreferences>(),
    ),
  );

  sl.registerLazySingleton<FavoritesRemoteDataSource>(
        () => FavoritesRemoteDataSource(
      firestore: sl<FirebaseFirestore>(),
    ),
  );

  sl.registerLazySingleton<MealMockDataSource>(
        () => MealMockDataSource(
      foodDataSource: sl<FoodMockDataSource>(),
    ),
  );

  // Mayar's Firestore meal data source.

  sl.registerLazySingleton<MealFirestoreDataSource>(
        () => MealFirestoreDataSource(
      firestore: sl<FirebaseFirestore>(),
      auth: sl<FirebaseAuth>(),
    ),
  );

  sl.registerLazySingleton<RecipeMockDataSource>(
        () => RecipeMockDataSource(),
  );

  sl.registerLazySingleton<AiDemoDataSource>(
        () => AiDemoDataSource(),
  );

  // ==============================
  // Featured Foods Service
  // ==============================

  // A single instance shares the cache and
  // in-flight requests across the application.
  //
  // Do not activate USDA featured foods in
  // explicit mock mode.

  if (!useMockFoodData) {
    sl.registerLazySingleton<FeaturedFoodsService>(
          () => FeaturedFoodsService(
        remoteDataSource: sl<UsdaRemoteDataSource>(),

        localDataSource:
        sl<FeaturedFoodsLocalDataSource>(),
      ),
    );
  }

  // ==============================
  // Repositories
  // ==============================

  sl.registerLazySingleton<ManualFoodRepository>(
        () => ManualFoodRepositoryImpl(
      localDataSource: sl<ManualFoodLocalDataSource>(),

      currentUserId: () => useMockFoodData
          ? 'nutrivision_mock_user'
          : sl<FirebaseAuth>().currentUser?.uid,
    ),
  );

  sl.registerLazySingleton<FoodRepository>(
        () => FoodRepositoryImpl(
      mockDataSource: sl<FoodMockDataSource>(),

      usdaRemoteDataSource: useMockFoodData
          ? null
          : sl<UsdaRemoteDataSource>(),

      openFoodFactsRemoteDataSource: useMockFoodData
          ? null
          : sl<OpenFoodFactsRemoteDataSource>(),

      featuredFoodsService: useMockFoodData
          ? null
          : sl<FeaturedFoodsService>(),

      manualFoodRepository:
      sl<ManualFoodRepository>(),

      currentManualUserId: () => useMockFoodData
          ? 'nutrivision_mock_user'
          : sl<FirebaseAuth>().currentUser?.uid,
    ),
  );

  sl.registerLazySingleton<FavoritesRepository>(
        () => FavoritesRepositoryImpl(
      localDataSource: sl<FavoritesLocalDataSource>(),

      remoteDataSource: useMockFoodData
          ? null
          : sl<FavoritesRemoteDataSource>(),

      firebaseAuth: useMockFoodData
          ? null
          : sl<FirebaseAuth>(),
    ),
  );

  // Mayar's meal repository with mock support.

  sl.registerLazySingleton<MealRepository>(
        () => MealRepositoryImpl(
      mockDataSource: sl<MealMockDataSource>(),

      remote: useMockFoodData
          ? null
          : sl<MealFirestoreDataSource>(),

      plannedRecipesRemote: useMockFoodData
          ? null
          : sl<MealPlanRemoteDataSource>(),
    ),
  );

  sl.registerLazySingleton<RecipeRepository>(
        () => RecipeRepositoryImpl(
      mockDataSource: sl<RecipeMockDataSource>(),
    ),
  );

  // ==============================
  // NutriAI & Meal Plans
  // ==============================

  sl.registerLazySingleton<AiDataSource>(
        () => useMockFoodData
        ? sl<AiDemoDataSource>()
        : AiFirebaseDataSource(
      recipes: sl<RecipeMockDataSource>(),
    ),
  );

  sl.registerLazySingleton<AiRepository>(
        () => AiRepositoryImpl(
      sl<AiDataSource>(),
    ),
  );

  sl.registerLazySingleton<MealPlanRemoteDataSource>(
        () => MealPlanRemoteDataSource(
      firestore: sl<FirebaseFirestore>(),
      auth: sl<FirebaseAuth>(),
    ),
  );

  sl.registerLazySingleton<MealPlanRepository>(
        () => MealPlanRepositoryImpl(
      remote: useMockFoodData
          ? null
          : sl<MealPlanRemoteDataSource>(),

      localMeals: sl<MealMockDataSource>(),
    ),
  );

  // ==============================
  // Use Cases
  // ==============================

  sl.registerLazySingleton<SearchFoodsUseCase>(
        () => SearchFoodsUseCase(
      sl<FoodRepository>(),
    ),
  );

  sl.registerLazySingleton<GetFoodDetailsUseCase>(
        () => GetFoodDetailsUseCase(
      sl<FoodRepository>(),
    ),
  );

  sl.registerLazySingleton<GetFoodByBarcodeUseCase>(
        () => GetFoodByBarcodeUseCase(
      sl<FoodRepository>(),
    ),
  );

  sl.registerLazySingleton<GetFavoritesUseCase>(
        () => GetFavoritesUseCase(
      sl<FavoritesRepository>(),
    ),
  );

  sl.registerLazySingleton<ToggleFavoriteUseCase>(
        () => ToggleFavoriteUseCase(
      sl<FavoritesRepository>(),
    ),
  );

  sl.registerLazySingleton<GetMealDetailsUseCase>(
        () => GetMealDetailsUseCase(
      sl<MealRepository>(),
    ),
  );

  sl.registerLazySingleton<UpdateMealUseCase>(
        () => UpdateMealUseCase(
      sl<MealRepository>(),
    ),
  );

  sl.registerLazySingleton<GetRecipeDetailsUseCase>(
        () => GetRecipeDetailsUseCase(
      sl<RecipeRepository>(),
    ),
  );

  sl.registerLazySingleton<SaveManualFoodUseCase>(
        () => SaveManualFoodUseCase(
      sl<ManualFoodRepository>(),
    ),
  );

  sl.registerLazySingleton<GetManualFoodsUseCase>(
        () => GetManualFoodsUseCase(
      sl<ManualFoodRepository>(),
    ),
  );

  // ==============================
  // Cubits
  // ==============================

  // Home Cubit — Mayar's integration.

  if (!useMockFoodData) {
    sl.registerFactory<HomeCubit>(
          () => HomeCubit(
        mealsSource: HomeMealsAdapter(
          sl<MealFirestoreDataSource>(),
        ),

        waterSource: HomeWaterAdapter(
          sl<MealFirestoreDataSource>(),
        ),

        goalsRepository: sl<GoalsRepository>(),

        sessionChanges: sl<FirebaseAuth>()
            .authStateChanges()
            .map((user) => user?.uid),
      ),
    );
  }

  sl.registerFactory<ManualFoodCubit>(
        () => ManualFoodCubit(
      saveManualFoodUseCase:
      sl<SaveManualFoodUseCase>(),
    ),
  );

  sl.registerFactory<BarcodeLookupCubit>(
        () => BarcodeLookupCubit(
      getFoodByBarcodeUseCase:
      sl<GetFoodByBarcodeUseCase>(),
    ),
  );

  sl.registerFactory<SearchFoodCubit>(
        () => SearchFoodCubit(
      searchFoodsUseCase: sl<SearchFoodsUseCase>(),

      foodRepository: sl<FoodRepository>(),
    ),
  );

  sl.registerFactory<FoodDetailsCubit>(
        () => FoodDetailsCubit(
      getFoodDetailsUseCase:
      sl<GetFoodDetailsUseCase>(),

      favoritesRepository:
      sl<FavoritesRepository>(),

      toggleFavoriteUseCase:
      sl<ToggleFavoriteUseCase>(),

      updateMealUseCase:
      sl<UpdateMealUseCase>(),
    ),
  );


  sl.registerFactory<MealDetailsCubit>(
        () => MealDetailsCubit(
      getMealDetailsUseCase:
      sl<GetMealDetailsUseCase>(),

      updateMealUseCase:
      sl<UpdateMealUseCase>(),

      favoritesRepository:
      sl<FavoritesRepository>(),

      toggleFavoriteUseCase:
      sl<ToggleFavoriteUseCase>(),
    ),
  );


  sl.registerFactory<RecipeDetailsCubit>(
        () => RecipeDetailsCubit(
      getRecipeDetailsUseCase:
      sl<GetRecipeDetailsUseCase>(),

      favoritesRepository:
      sl<FavoritesRepository>(),

      toggleFavoriteUseCase:
      sl<ToggleFavoriteUseCase>(),

      updateMealUseCase:
      sl<UpdateMealUseCase>(),
    ),
  );

  sl.registerFactory<NutriAiCubit>(
        () => NutriAiCubit(
      sl<AiRepository>(),
      sl<UpdateMealUseCase>(),
      sl<MealPlanRepository>(),
    ),
  );

  sl.registerFactoryParam<
      FavoritesCubit,
      FavoriteType,
      void>(
        (initialTab, _) => FavoritesCubit(
      getFavoritesUseCase:
      sl<GetFavoritesUseCase>(),

      favoritesRepository:
      sl<FavoritesRepository>(),

      initialTab: initialTab,
    ),
  );

  // ==============================
  // Personalization
  // ==============================

  // Data Source.

  sl.registerLazySingleton<PersonalizationRemoteDataSource>(
        () => PersonalizationRemoteDataSource(
      sl<FirebaseFirestore>(),
    ),
  );

  // Repository.

  sl.registerLazySingleton<PersonalizationRepository>(
        () => PersonalizationRepositoryImpl(
      sl<PersonalizationRemoteDataSource>(),
      sl<FirebaseAuth>(),
    ),
  );

  // Use Cases.

  sl.registerLazySingleton<GetPersonalization>(
        () => GetPersonalization(
      sl<PersonalizationRepository>(),
    ),
  );

  sl.registerLazySingleton<SavePersonalization>(
        () => SavePersonalization(
      sl<PersonalizationRepository>(),

      calculator: sl<NutritionGoalsCalculator>(),

      ensureUserGoals:
      sl<EnsureUserGoalsUsecase>(),

      onGoalsError: (error, stackTrace) {
        developer.log(
          'Initial goals initialization failed.',
          name: 'NutriVision.Personalization',
        );
      },
    ),
  );

  // Cubit.

  sl.registerFactory<PersonalizationCubit>(
        () => PersonalizationCubit(
      sl<GetPersonalization>(),
      sl<SavePersonalization>(),
    ),
  );

  // ==============================
  // Goals
  // ==============================

  sl.registerLazySingleton<GoalsRemoteDataSource>(
        () => GoalsRemoteDataSource(
      firestore: sl<FirebaseFirestore>(),
      auth: sl<FirebaseAuth>(),
    ),
  );

  sl.registerLazySingleton<GoalsRepository>(
        () => GoalsRepositoryImpl(
      remoteDataSource: sl<GoalsRemoteDataSource>(),
    ),
  );

  sl.registerLazySingleton<GetGoalsUsecase>(
        () => GetGoalsUsecase(
      sl<GoalsRepository>(),
    ),
  );

  sl.registerLazySingleton<SaveGoalsUsecase>(
        () => SaveGoalsUsecase(
      sl<GoalsRepository>(),
    ),
  );

  sl.registerFactory<GoalsCubit>(
        () => GoalsCubit(
      getGoalsUseCase: sl<GetGoalsUsecase>(),
      saveGoalsUseCase: sl<SaveGoalsUsecase>(),
    ),
  );

  sl.registerLazySingleton<EnsureUserGoalsUsecase>(
        () => EnsureUserGoalsUsecase(
      sl<GoalsRepository>(),
    ),
  );

  sl.registerLazySingleton<NutritionGoalsCalculator>(
        () => const NutritionGoalsCalculator(),
  );

  // ==============================
  // Meal History
  // ==============================

  sl.registerFactory<HistoryCubit>(
        () => HistoryCubit(
      mealRepository: sl<MealRepository>(),
      goalsRepository: sl<GoalsRepository>(),
    ),
  );

  // ==============================
  // Progress
  // ==============================

  sl.registerFactory<ProgressCubit>(
        () => ProgressCubit(
      mealRepository: sl<MealRepository>(),

      goalsRepository: sl<GoalsRepository>(),

      mealDataSource: sl<MealFirestoreDataSource>(),

      weightRepository: sl<WeightRepository>(),
    ),
  );

  // ==============================
  // Weight
  // ==============================

  sl.registerLazySingleton<WeightRemoteDataSource>(
        () => WeightRemoteDataSource(
      firestore: sl<FirebaseFirestore>(),
      auth: sl<FirebaseAuth>(),
    ),
  );

  sl.registerLazySingleton<WeightRepository>(
        () => WeightRepositoryImpl(
      remoteDataSource: sl<WeightRemoteDataSource>(),
    ),
  );

  sl.registerLazySingleton<GetWeightLogsUsecase>(
        () => GetWeightLogsUsecase(
      sl<WeightRepository>(),
    ),
  );

  sl.registerLazySingleton<AddWeightLogUsecase>(
        () => AddWeightLogUsecase(
      sl<WeightRepository>(),
    ),
  );

  sl.registerFactory<WeightCubit>(
        () => WeightCubit(
      getWeightLogsUseCase:
      sl<GetWeightLogsUsecase>(),

      addWeightLogUseCase:
      sl<AddWeightLogUsecase>(),
    ),
  );
}
