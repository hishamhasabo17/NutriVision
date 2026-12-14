import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/fatsecret_remote_datasource.dart';

Map<String, dynamic> response(Object foods) => {
  'foods_search': {'total_results': '1', 'results': {'food': foods}},
};

Map<String, dynamic> food({String id = '123', String unit = 'g'}) => {
  'food_id': id,
  'food_name': 'Example food',
  'servings': {
    'serving': {
      'metric_serving_amount': '50',
      'metric_serving_unit': unit,
      'calories': '80',
      'protein': '5',
      'carbohydrate': '10',
      'fat': '2',
    },
  },
};

void main() {
  test('normalizes gram-based serving to 100 grams', () {
    final result = FatSecretRemoteDataSource.parse(response(food())).single;
    expect(result.nutrition!.calories, 160);
    expect(result.nutrition!.protein, 10);
    expect(result.nutrition!.carbs, 20);
    expect(result.nutrition!.fat, 4);
  });

  test('does not treat milliliters as grams', () {
    final result = FatSecretRemoteDataSource.parse(response(food(unit: 'ml')));
    expect(result.single.nutrition, isNull);
  });

  test('handles singleton objects and deduplicates identities', () {
    final result = FatSecretRemoteDataSource.parse(response([food(), food()]));
    expect(result, hasLength(1));
  });

  test('does not invent missing nutrition values', () {
    final item = food();
    (item['servings']['serving'] as Map).remove('protein');
    expect(FatSecretRemoteDataSource.parse(response(item)).single.nutrition, isNull);
  });

  test('accepts only the documented HTTPS image host', () {
    final item = food();
    item['food_images'] = {'food_image': [
      {'image_url': 'http://www.foodimagedb.com/example.png'},
      {'image_url': 'https://invalid.example/image.png'},
      {'image_url': 'https://www.foodimagedb.com/example_400x400.png'},
    ]};
    expect(FatSecretRemoteDataSource.parse(response(item)).single.imageUrl,
      'https://www.foodimagedb.com/example_400x400.png');
  });

  test('handles explicit zero results', () {
    expect(FatSecretRemoteDataSource.parse({'foods_search': {'total_results': '0'}}), isEmpty);
  });

  test('rejects malformed response', () {
    expect(() => FatSecretRemoteDataSource.parse({'error': 'example'}),
      throwsA(isA<FatSecretRequestException>()));
  });
  test('parses details by matching food ID and normalizes nutrition', () {
    final result = FatSecretRemoteDataSource.parseDetails(
      {'food': food()}, foodId: '123',
    );
    expect(result.id, '123');
    expect(result.nutrition!.calories, 160);
  });

  test('rejects a details response for a different food', () {
    expect(() => FatSecretRemoteDataSource.parseDetails(
      {'food': food()}, foodId: '456',
    ), throwsA(isA<FatSecretRequestException>()));
  });

  test('rejects missing details envelope', () {
    expect(() => FatSecretRemoteDataSource.parseDetails(
      {'error': 'example'}, foodId: '123',
    ), throwsA(isA<FatSecretRequestException>()));
  });
}
