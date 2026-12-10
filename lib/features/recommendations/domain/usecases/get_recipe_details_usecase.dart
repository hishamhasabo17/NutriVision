
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:nutrivision/features/recommendations/domain/repositories/recipe_repository.dart';

class GetRecipeDetailsUseCase {
  final RecipeRepository repository;

  const GetRecipeDetailsUseCase(
      this.repository,
      );

  Future<RecipeEntity?> call(String id) async {
    if (id.trim().isEmpty) {
      return null;
    }

    final recipe =
    await repository.getRecipeById(id);

    if (recipe == null ||
        recipe.id != id) {
      return null;
    }

    return recipe;
  }
}
