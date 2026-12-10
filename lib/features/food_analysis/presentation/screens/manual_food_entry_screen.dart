import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/app_back_button.dart';
import 'package:nutrivision/core/widgets/nutri_card.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/manual_food_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/manual_food_state.dart';

import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/serving_size_policy.dart';

class ManualFoodEntryScreen extends StatelessWidget {
  final String? targetMealId;

  const ManualFoodEntryScreen({
    super.key,
    this.targetMealId,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ManualFoodCubit>(
      create: (_) => sl<ManualFoodCubit>(),
      child: _ManualFoodEntryView(
        targetMealId: targetMealId,
      ),
    );
  }
}

class _ManualFoodEntryView extends StatefulWidget {
  final String? targetMealId;

  const _ManualFoodEntryView({
    this.targetMealId,
  });

  @override
  State<_ManualFoodEntryView> createState() =>
      _ManualFoodEntryViewState();
}

class _ManualFoodEntryViewState
    extends State<_ManualFoodEntryView> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();

  final _servingController =
  TextEditingController(text: '100');

  final _caloriesController = TextEditingController();

  final _proteinController = TextEditingController();

  final _carbsController = TextEditingController();

  final _fatController = TextEditingController();

  final _fiberController = TextEditingController();

  final _sugarController = TextEditingController();

  ServingUnit _servingUnit = ServingUnit.grams;

  // --------------------------------------------------
  // Normalize Arabic, Persian and English numbers.
  // --------------------------------------------------

  String _normalizeNumber(String input) {
    final buffer = StringBuffer();

    for (final codeUnit in input.trim().codeUnits) {
      if (codeUnit >= 0x0660 &&
          codeUnit <= 0x0669) {
        buffer.writeCharCode(
          0x0030 + codeUnit - 0x0660,
        );
      } else if (codeUnit >= 0x06F0 &&
          codeUnit <= 0x06F9) {
        buffer.writeCharCode(
          0x0030 + codeUnit - 0x06F0,
        );
      } else if (codeUnit == 0x066B ||
          codeUnit == 0x002C) {
        buffer.write('.');
      } else {
        buffer.writeCharCode(codeUnit);
      }
    }

    return buffer.toString();
  }

  double? _parseNumber(String input) {
    final normalized = _normalizeNumber(input);

    if (!RegExp(
      r'^(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)$',
    ).hasMatch(normalized)) {
      return null;
    }

    final value = double.tryParse(normalized);

    if (value == null || !value.isFinite) {
      return null;
    }

    return value;
  }

  // --------------------------------------------------
  // Form validation.
  // --------------------------------------------------

  String? _validateName(String? value) {
    final l10n = AppLocalizations.of(context);

    final name = value?.trim() ?? '';

    if (name.isEmpty || name.length > 120) {
      return l10n.manualFoodInvalidName;
    }

    return null;
  }


  String? _validateNumber(
      String? value, {
        bool optional = false,
        bool positiveOnly = false,
      }) {
    final l10n = AppLocalizations.of(context);

    final input = value?.trim() ?? '';

    if (optional && input.isEmpty) {
      return null;
    }

    final number = _parseNumber(input);

    if (positiveOnly) {
      if (number == null ||
          !ServingSizePolicy.isValidManualServing(
            number,
          )) {
        return l10n.manualFoodInvalidServing;
      }

      return null;
    }

    if (number == null || number < 0) {
      return l10n.manualFoodInvalidNutrient;
    }

    return null;
  }


  // --------------------------------------------------
  // Optional nutrition values.
  //
  // Empty input remains unknown rather than zero.
  // --------------------------------------------------

  double? _optionalNumber(
      TextEditingController controller,
      ) {
    if (controller.text.trim().isEmpty) {
      return null;
    }

    return _parseNumber(controller.text);
  }

  // --------------------------------------------------
  // Clear previous submission errors on form edits.
  // --------------------------------------------------

  void _onFormChanged() {
    context.read<ManualFoodCubit>().clearErrors();
  }

  // --------------------------------------------------
  // Save manual food.
  // --------------------------------------------------

  Future<void> _submit() async {
    final cubit = context.read<ManualFoodCubit>();

    if (!cubit.state.canSubmit) {
      return;
    }

    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final input = ManualFoodInput(
      name: _nameController.text.trim(),

      servingAmount:
      _parseNumber(_servingController.text)!,

      servingUnit: _servingUnit,

      calories:
      _parseNumber(_caloriesController.text)!,

      protein:
      _parseNumber(_proteinController.text)!,

      carbs:
      _parseNumber(_carbsController.text)!,

      fat:
      _parseNumber(_fatController.text)!,

      fiber: _optionalNumber(_fiberController),

      sugar: _optionalNumber(_sugarController),
    );

    await cubit.saveFood(input);
  }

  // --------------------------------------------------
  // Form field decoration.
  // --------------------------------------------------

  InputDecoration _decoration({
    required String label,
    String? hint,
    IconData? icon,
  }) {
    return InputDecoration(
      labelText: label,

      hintText: hint,

      prefixIcon: icon == null
          ? null
          : Icon(
        icon,
        color: context.nutriPrimary,
      ),

      filled: true,

      fillColor: context.nutriBackground,

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: context.nutriBorder,
        ),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: context.nutriPrimary,
          width: 1.5,
        ),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.error,
        ),
      ),

      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.error,
          width: 1.5,
        ),
      ),

      contentPadding:
      const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 16,
      ),

      errorMaxLines: 3,
    );
  }

  // --------------------------------------------------
  // Section title.
  // --------------------------------------------------

  Widget _sectionTitle(String title) {
    return Text(
      title,

      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: context.nutriTextPrimary,
      ),
    );
  }

  // --------------------------------------------------
  // Header.
  // --------------------------------------------------

  Widget _buildHeader(AppLocalizations l10n) {
    return Row(
      children: [
        const AppBackButton(),

        const SizedBox(width: 12),

        Expanded(
          child: Text(
            l10n.manualFoodTitle,

            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: context.nutriTextPrimary,
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // Introduction card.
  // --------------------------------------------------

  Widget _buildIntro(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(22),

      decoration: BoxDecoration(
        color: context.nutriIconTint,
        borderRadius: BorderRadius.circular(24),
      ),

      child: Column(
        children: [
          Icon(
            Icons.restaurant_menu_rounded,

            size: 48,

            color: context.nutriPrimary,
          ),

          const SizedBox(height: 14),

          Text(
            l10n.manualFoodHeading,

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: context.nutriTextPrimary,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            l10n.manualFoodDescription,

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: context.nutriTextSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // Reusable numeric field.
  // --------------------------------------------------

  Widget _numberField({
    required String fieldKey,
    required TextEditingController controller,
    required String label,
    required bool enabled,
    bool optional = false,
    bool positiveOnly = false,
    IconData? icon,
  }) {
    return TextFormField(
      key: ValueKey(fieldKey),

      controller: controller,

      enabled: enabled,

      keyboardType:
      const TextInputType.numberWithOptions(
        decimal: true,
      ),

      textInputAction: TextInputAction.next,

      textDirection: TextDirection.ltr,

      decoration: _decoration(
        label: label,
        hint: '0',
        icon: icon,
      ),

      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: context.nutriTextPrimary,
      ),

      validator: (value) => _validateNumber(
        value,
        optional: optional,
        positiveOnly: positiveOnly,
      ),

      onChanged: (_) => _onFormChanged(),
    );
  }

  // --------------------------------------------------
  // Food name and serving information.
  // --------------------------------------------------

  Widget _buildFoodInformation(
      AppLocalizations l10n,
      bool enabled,
      ) {
    return NutriCard(
      padding: const EdgeInsets.all(16),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.stretch,

        children: [
          TextFormField(
            key: const ValueKey('manual_food_name'),

            controller: _nameController,

            enabled: enabled,

            textCapitalization:
            TextCapitalization.sentences,

            textInputAction: TextInputAction.next,

            maxLength: 120,

            decoration: _decoration(
              label: l10n.manualFoodName,
              hint: l10n.manualFoodNameHint,
              icon: Icons.restaurant_rounded,
            ),

            validator: _validateName,

            onChanged: (_) => _onFormChanged(),
          ),

          const SizedBox(height: 16),

          _numberField(
            fieldKey: 'manual_food_serving',

            controller: _servingController,

            label: l10n.manualFoodServingSize,

            enabled: enabled,

            positiveOnly: true,

            icon: Icons.scale_outlined,
          ),

          const SizedBox(height: 16),

          DropdownButtonFormField<ServingUnit>(
            key: const ValueKey('manual_food_unit'),

            initialValue: _servingUnit,

            isExpanded: true,

            decoration: _decoration(
              label: l10n.manualFoodServingUnit,
            ),

            items: [
              DropdownMenuItem(
                value: ServingUnit.grams,
                child: Text(
                  l10n.manualFoodGrams,
                ),
              ),

              DropdownMenuItem(
                value: ServingUnit.milliliters,
                child: Text(
                  l10n.manualFoodMilliliters,
                ),
              ),
            ],

            onChanged: enabled
                ? (value) {
              if (value == null) return;

              setState(() {
                _servingUnit = value;
              });

              _onFormChanged();
            }
                : null,
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // Nutrition information.
  // --------------------------------------------------

  Widget _buildNutrition(
      AppLocalizations l10n,
      bool enabled,
      ) {
    return NutriCard(
      padding: const EdgeInsets.all(16),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.stretch,

        children: [
          _sectionTitle(
            l10n.manualFoodNutrition,
          ),

          const SizedBox(height: 18),

          _numberField(
            fieldKey: 'manual_food_calories',

            controller: _caloriesController,

            label: l10n.manualFoodCalories,

            enabled: enabled,

            icon: Icons.local_fire_department_outlined,
          ),

          const SizedBox(height: 14),

          _numberField(
            fieldKey: 'manual_food_protein',

            controller: _proteinController,

            label: l10n.manualFoodProtein,

            enabled: enabled,
          ),

          const SizedBox(height: 14),

          _numberField(
            fieldKey: 'manual_food_carbs',

            controller: _carbsController,

            label: l10n.manualFoodCarbs,

            enabled: enabled,
          ),

          const SizedBox(height: 14),

          _numberField(
            fieldKey: 'manual_food_fat',

            controller: _fatController,

            label: l10n.manualFoodFat,

            enabled: enabled,
          ),

          const SizedBox(height: 14),

          _numberField(
            fieldKey: 'manual_food_fiber',

            controller: _fiberController,

            label: l10n.manualFoodFiber,

            enabled: enabled,

            optional: true,
          ),

          const SizedBox(height: 14),

          _numberField(
            fieldKey: 'manual_food_sugar',

            controller: _sugarController,

            label: l10n.manualFoodSugar,

            enabled: enabled,

            optional: true,
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // Save and validation errors.
  // --------------------------------------------------

  Widget _buildError(
      ManualFoodState state,
      AppLocalizations l10n,
      ) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),

      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Icon(
            Icons.error_outline_rounded,

            color: colors.onErrorContainer,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              state.isFailure
                  ? l10n.manualFoodSaveFailed
                  : l10n.manualFoodInvalidNutrition,

              style: TextStyle(
                color: colors.onErrorContainer,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // Save button.
  // --------------------------------------------------

  Widget _buildSaveButton(
      ManualFoodState state,
      AppLocalizations l10n,
      ) {
    return SizedBox(
      height: 56,

      width: double.infinity,

      child: FilledButton.icon(
        key: const ValueKey('manual_food_save'),

        onPressed: state.canSubmit
            ? () => _submit()
            : null,

        icon: state.isSaving
            ? const SizedBox(
          width: 20,
          height: 20,

          child: CircularProgressIndicator(
            strokeWidth: 2,
          ),
        )
            : const Icon(
          Icons.save_outlined,
        ),

        label: Text(
          state.isSaving
              ? l10n.manualFoodSaving
              : l10n.manualFoodSave,

          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),

        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // Source attribution.
  // --------------------------------------------------

  Widget _buildSourceNote(
      AppLocalizations l10n,
      ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,

      children: [
        Icon(
          Icons.info_outline_rounded,

          size: 17,

          color: context.nutriTextSecondary,
        ),

        const SizedBox(width: 8),

        Flexible(
          child: Text(
            l10n.manualFoodSourceNote,

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: context.nutriTextSecondary,
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // Dispose controllers.
  // --------------------------------------------------

  @override
  void dispose() {
    _nameController.dispose();

    _servingController.dispose();

    _caloriesController.dispose();

    _proteinController.dispose();

    _carbsController.dispose();

    _fatController.dispose();

    _fiberController.dispose();

    _sugarController.dispose();

    super.dispose();
  }

  // --------------------------------------------------
  // Main screen.
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocConsumer<
        ManualFoodCubit,
        ManualFoodState>(
      listenWhen: (previous, current) =>
      !previous.isSuccess &&
          current.isSuccess,


      listener: (context, state) {
        final food = state.food;

        if (food == null || !context.mounted) {
          return;
        }

        if (ModalRoute.of(context)?.isCurrent != true) {
          return;
        }

        Navigator.of(context)
            .pushReplacementNamed<void, bool>(
          AppRoutes.foodDetails,

          result: true,

          arguments: FoodDetailsArgs(
            foodId: food.id,
            initialFood: food,
            targetMealId: widget.targetMealId,
          ),
        );
      },


      builder: (context, state) {
        final enabled = state.canSubmit;

        return PopScope(
          canPop: !state.isSaving,

          child: Scaffold(
            backgroundColor:
            context.nutriBackground,

            body: SafeArea(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior
                    .onDrag,

                padding: const EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  24,
                ),

                child: Form(
                  key: _formKey,

                  autovalidateMode:
                  AutovalidateMode.onUserInteraction,

                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.stretch,

                    children: [
                      _buildHeader(l10n),

                      const SizedBox(height: 24),

                      _buildIntro(l10n),

                      const SizedBox(height: 20),

                      _buildFoodInformation(
                        l10n,
                        enabled,
                      ),

                      const SizedBox(height: 20),

                      _buildNutrition(
                        l10n,
                        enabled,
                      ),

                      if (state.hasError) ...[
                        const SizedBox(height: 16),

                        _buildError(
                          state,
                          l10n,
                        ),
                      ],

                      const SizedBox(height: 24),

                      _buildSaveButton(
                        state,
                        l10n,
                      ),

                      const SizedBox(height: 16),

                      _buildSourceNote(l10n),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

