
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/core/di/injection_container.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/featured_foods_local_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/usda_remote_datasource.dart';

import 'package:nutrivision/features/food_analysis/data/services/featured_foods_service.dart';

import 'package:nutrivision/features/food_analysis/data/repositories/food_repository_impl.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/food_repository.dart';

import 'package:nutrivision/features/food_analysis/domain/usecases/search_foods_usecase.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/search_food_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await sl.reset();

    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await sl.reset();
  });

  group('Featured Foods Production DI', () {
    setUp(() async {
      await initServiceLocator(
        useMockFoodData: false,
      );
    });

    test('registers featured foods local data source', () {
      expect(
        sl.isRegistered<FeaturedFoodsLocalDataSource>(),
        isTrue,
      );
    });

    test('registers featured foods service', () {
      expect(
        sl.isRegistered<FeaturedFoodsService>(),
        isTrue,
      );
    });

    test('local data source is a singleton', () {
      final first = sl<FeaturedFoodsLocalDataSource>();
      final second = sl<FeaturedFoodsLocalDataSource>();

      expect(
        identical(first, second),
        isTrue,
      );
    });

    test('featured foods service is a singleton', () {
      final first = sl<FeaturedFoodsService>();
      final second = sl<FeaturedFoodsService>();

      expect(
        identical(first, second),
        isTrue,
      );
    });

    test('local data source uses registered preferences', () {
      final local = sl<FeaturedFoodsLocalDataSource>();

      final preferences = sl<SharedPreferences>();

      expect(
        identical(local.preferences, preferences),
        isTrue,
      );
    });

    test('service uses registered local data source', () {
      final service = sl<FeaturedFoodsService>();

      expect(
        identical(
          service.localDataSource,
          sl<FeaturedFoodsLocalDataSource>(),
        ),
        isTrue,
      );
    });

    test('service uses registered USDA remote data source', () {
      final service = sl<FeaturedFoodsService>();

      expect(
        identical(
          service.remoteDataSource,
          sl<UsdaRemoteDataSource>(),
        ),
        isTrue,
      );
    });

    test('repository receives featured foods service', () {
      final repository =
      sl<FoodRepository>() as FoodRepositoryImpl;

      expect(
        repository.featuredFoodsService,
        isNotNull,
      );

      expect(
        identical(
          repository.featuredFoodsService,
          sl<FeaturedFoodsService>(),
        ),
        isTrue,
      );
    });

    test('repository and service share USDA data source', () {
      final repository =
      sl<FoodRepository>() as FoodRepositoryImpl;

      final service = sl<FeaturedFoodsService>();

      expect(
        identical(
          repository.usdaRemoteDataSource,
          service.remoteDataSource,
        ),
        isTrue,
      );
    });

    test('food repository remains a singleton', () {
      expect(
        identical(
          sl<FoodRepository>(),
          sl<FoodRepository>(),
        ),
        isTrue,
      );
    });

    test('search use case resolves successfully', () {
      expect(
        sl<SearchFoodsUseCase>(),
        isA<SearchFoodsUseCase>(),
      );
    });

    test('search cubit receives registered repository', () async {
      final cubit = sl<SearchFoodCubit>();

      try {
        expect(
          identical(
            cubit.foodRepository,
            sl<FoodRepository>(),
          ),
          isTrue,
        );
      } finally {
        await cubit.close();
      }
    });

    test('search cubit remains a factory', () async {
      final first = sl<SearchFoodCubit>();
      final second = sl<SearchFoodCubit>();

      try {
        expect(
          identical(first, second),
          isFalse,
        );

        expect(
          identical(
            first.foodRepository,
            second.foodRepository,
          ),
          isTrue,
        );
      } finally {
        await first.close();
        await second.close();
      }
    });
  });

  group('Featured Foods Mock Mode DI', () {
    setUp(() async {
      await initServiceLocator(
        useMockFoodData: true,
      );
    });

    test('does not register featured foods service', () {
      expect(
        sl.isRegistered<FeaturedFoodsService>(),
        isFalse,
      );
    });

    test('local data source remains registered', () {
      expect(
        sl.isRegistered<FeaturedFoodsLocalDataSource>(),
        isTrue,
      );
    });

    test('repository does not receive featured foods service', () {
      final repository =
      sl<FoodRepository>() as FoodRepositoryImpl;

      expect(
        repository.featuredFoodsService,
        isNull,
      );
    });

    test('repository does not receive USDA remote data source', () {
      final repository =
      sl<FoodRepository>() as FoodRepositoryImpl;

      expect(
        repository.usdaRemoteDataSource,
        isNull,
      );
    });

    test('repository does not receive barcode remote data source', () {
      final repository =
      sl<FoodRepository>() as FoodRepositoryImpl;

      expect(
        repository.openFoodFactsRemoteDataSource,
        isNull,
      );
    });

    test('empty search continues using legacy mock foods', () async {
      final repository = sl<FoodRepository>();

      final foods = await repository.searchFoods();

      expect(foods, isNotEmpty);

      expect(
        foods.every(
              (food) => food.source == FoodSource.mock,
        ),
        isTrue,
      );
    });

    test('paginated search continues using mock foods', () async {
      final repository =
      sl<FoodRepository>() as PaginatedFoodRepository;

      final page = await repository.searchFoodsPage();

      expect(page.results, isNotEmpty);
      expect(page.hasMore, isFalse);
      expect(page.nextCursor, isNull);

      expect(
        page.results.every(
              (food) => food.source == FoodSource.mock,
        ),
        isTrue,
      );
    });

    test('search cubit resolves in mock mode', () async {
      final cubit = sl<SearchFoodCubit>();

      try {
        expect(
          cubit,
          isA<SearchFoodCubit>(),
        );
      } finally {
        await cubit.close();
      }
    });
  });
}
