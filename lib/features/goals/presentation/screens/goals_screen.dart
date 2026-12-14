import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/theme/light_theme.dart';
import 'package:nutrivision/features/goals/presentation/cubit/goals_cubit.dart';
import 'package:nutrivision/features/goals/domain/entities/user_goals_entity.dart';
import 'package:nutrivision/l10n/app_localizations.dart';
import '../cubit/goals_state.dart';
import '../widgets/goals_card.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<GoalsCubit>()..loadGoals(),
      child: const _GoalsView(),
    );
  }
}

class _GoalsView extends StatefulWidget {
  const _GoalsView();

  @override
  State<_GoalsView> createState() => _GoalsViewState();
}

class _GoalsViewState extends State<_GoalsView> {
  double dailyCaloriesValue = 0;
  double dailyCaloriesMax = 3400;

  double proteinValue = 0;
  double proteinMax = 205;

  double carbsValue = 0;
  double fatValue = 0;

  double waterValue = 0;
  double waterMax = 3.9;

  double weightValue = 0;
  double weightMax = 92.5;

  UserGoalsEntity? _loadedGoals;

  bool _hasLoaded = false;
  bool _isDialogOpen = false;

  bool get _validGoals =>
      dailyCaloriesValue.isFinite &&
          dailyCaloriesValue.round() > 0 &&
          proteinValue.isFinite &&
          proteinValue.round() > 0 &&
          carbsValue.isFinite &&
          carbsValue >= 0 &&
          fatValue.isFinite &&
          fatValue >= 0 &&
          waterValue.isFinite &&
          waterValue >= 0.5 &&
          waterValue <= 4 &&
          weightValue.isFinite &&
          weightValue > 0;

  int calculatePercent(double current, double max) {
    if (!current.isFinite ||
        !max.isFinite ||
        max <= 0) {
      return 0;
    }

    return ((current / max) * 100)
        .clamp(0.0, 100.0)
        .round();
  }

  double? extractNumber(String text) {
    String cleaned = text.trim();

    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    const persianDigits = '۰۱۲۳۴۵۶۷۸۹';

    for (int i = 0; i < 10; i++) {
      cleaned = cleaned
          .replaceAll(arabicDigits[i], '$i')
          .replaceAll(persianDigits[i], '$i');
    }

    cleaned = cleaned
        .replaceAll('٫', '.')
        .replaceAll('٬', ',');

    if (RegExp(
      r'^\d{1,3}(,\d{3})+(\.\d+)?$',
    ).hasMatch(cleaned)) {
      cleaned = cleaned.replaceAll(',', '');
    } else {
      cleaned = cleaned.replaceAll(',', '.');
    }

    if (!RegExp(
      r'^\d+(\.\d+)?$',
    ).hasMatch(cleaned)) {
      return null;
    }

    final parsed = double.tryParse(cleaned);

    if (parsed == null ||
        !parsed.isFinite ||
        parsed <= 0) {
      return null;
    }

    return parsed;
  }

  bool get _canEdit {
    if (!_hasLoaded || !mounted) return false;

    final state = context.read<GoalsCubit>().state;

    return state is GoalsLoaded ||
        state is GoalsSaved;
  }

  // ==============================
  // Edit goal
  // ==============================

  Future<void> editGoalDialog(
      String label,
      String currentText,
      ValueChanged<double> onSaveNumber, {
        bool Function(double)? isValid,
      }) async {
    if (!_canEdit || _isDialogOpen) return;

    final l10n = AppLocalizations.of(context);

    String inputValue = currentText;

    _isDialogOpen = true;

    try {
      final result = await showDialog<double>(
        context: context,
        builder: (dialogContext) {
          final formKey = GlobalKey<FormState>();

          return AlertDialog(
            backgroundColor: context.nutriSurface,
            title: Text(
              l10n.editGoal(label),
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: context.nutriTextPrimary,
              ),
            ),
            content: Form(
              key: formKey,
              child: TextFormField(
                initialValue: currentText,
                keyboardType:
                const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.start,
                onChanged: (value) {
                  inputValue = value;
                },
                validator: (value) {
                  final parsed =
                  extractNumber(value ?? '');

                  if (parsed == null ||
                      (isValid != null &&
                          !isValid(parsed))) {
                    return l10n.invalidGoalValue;
                  }

                  return null;
                },
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 15,
                  color: context.nutriTextPrimary,
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: Text(
                  l10n.cancel,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    color: context.nutriTextSecondary,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  if (formKey.currentState
                      ?.validate() !=
                      true) {
                    return;
                  }

                  final parsed =
                  extractNumber(inputValue);

                  if (parsed != null) {
                    Navigator.pop(
                      dialogContext,
                      parsed,
                    );
                  }
                },
                child: Text(
                  l10n.save,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    color: context.nutriOnPrimary,
                  ),
                ),
              ),
            ],
          );
        },
      );

      if (!mounted ||
          result == null ||
          !_canEdit) {
        return;
      }

      onSaveNumber(result);
    } finally {
      _isDialogOpen = false;
    }
  }

  // ==============================
  // Apply loaded goals
  // ==============================

  void _applyGoals(UserGoalsEntity? goals) {
    setState(() {
      _hasLoaded = true;
      _loadedGoals = goals;

      dailyCaloriesValue =
          goals?.dailyCalories.toDouble() ?? 0;

      proteinValue =
          goals?.dailyProteinGrams.toDouble() ?? 0;

      carbsValue =
          goals?.dailyCarbsGrams.toDouble() ?? 0;

      fatValue =
          goals?.dailyFatGrams.toDouble() ?? 0;

      waterValue =
          (goals?.dailyWaterMl ?? 0) / 1000;

      weightValue =
          goals?.targetWeightKg ?? 0;
    });
  }

  // ==============================
  // Reload goals
  // ==============================

  void _reloadGoals() {
    setState(() {
      _hasLoaded = false;
      _loadedGoals = null;

      dailyCaloriesValue = 0;
      proteinValue = 0;
      carbsValue = 0;
      fatValue = 0;
      waterValue = 0;
      weightValue = 0;
    });

    context.read<GoalsCubit>().loadGoals();
  }

  // ==============================
  // Save goals
  // ==============================

  void _saveGoals() {
    if (!_canEdit || !_validGoals) return;

    final goals = UserGoalsEntity(
      dailyCalories: dailyCaloriesValue.round(),
      dailyProteinGrams: proteinValue.round(),
      dailyCarbsGrams: carbsValue.round(),
      dailyFatGrams: fatValue.round(),
      dailyWaterMl: (waterValue * 1000).round(),
      targetWeightKg: weightValue,
      goalType: _loadedGoals?.goalType ?? '',
    );

    context.read<GoalsCubit>().saveGoals(goals);
  }

  // ==============================
  // UI
  // ==============================

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final locale = Localizations.localeOf(context);
    final arabic = locale.languageCode == 'ar';

    final numberFormat =
    NumberFormat.decimalPattern(locale.toString());

    final notSet = arabic
        ? 'غير محدد'
        : 'Not set';

    String displayValue(
        double value,
        String unit, {
          bool rounded = false,
        }) {
      if (!value.isFinite || value <= 0) {
        return notSet;
      }

      final number = rounded
          ? value.round()
          : value;

      return '${numberFormat.format(number)} $unit';
    }

    String editValue(double value) {
      return value > 0 ? value.toString() : '';
    }

    final caloriesPercent = calculatePercent(
      dailyCaloriesValue,
      dailyCaloriesMax,
    );

    final proteinPercent = calculatePercent(
      proteinValue,
      proteinMax,
    );

    // These two bars represent the share of the calorie target,
    // not the amount consumed today.
    final carbsPercent = calculatePercent(
      carbsValue * 4,
      dailyCaloriesValue,
    );

    final fatPercent = calculatePercent(
      fatValue * 9,
      dailyCaloriesValue,
    );

    final waterPercent = calculatePercent(
      waterValue,
      waterMax,
    );

    final weightPercent = calculatePercent(
      weightValue,
      weightMax,
    );

    return BlocConsumer<GoalsCubit, GoalsState>(
      listener: (context, state) {
        if (state is GoalsLoaded) {
          _applyGoals(state.goals);
        } else if (state is GoalsSaved) {
          _applyGoals(state.goals);

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: context.nutriPrimary,
              content: Text(
                l10n.goalsSaved,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  color: context.nutriOnPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          );
        } else if (state is GoalsError) {
          setState(() {
            _hasLoaded = false;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
            ),
          );
        }
      },
      builder: (context, state) {
        final saving = state is GoalsSaving;

        return Scaffold(
          backgroundColor: context.nutriBackground,
          appBar: AppBar(
            leadingWidth: 64,
            leading: Padding(
              padding:
              const EdgeInsetsDirectional.only(
                start: 16,
              ),
              child: Center(
                child: InkWell(
                  onTap: saving
                      ? null
                      : () {
                    Navigator.maybePop(context);
                  },
                  borderRadius:
                  BorderRadius.circular(14),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: context.nutriSurface,
                      borderRadius:
                      BorderRadius.circular(14),
                      border: Border.all(
                        color: context.nutriBorder,
                      ),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Icon(
                        arabic
                            ? Icons.chevron_right
                            : Icons.chevron_left,
                        color: context.nutriTextPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            title: Text(
              l10n.goals,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: context.nutriTextPrimary,
              ),
            ),
          ),

          body: state is GoalsError
              ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 42,
                    color:
                    context.nutriTextSecondary,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    arabic
                        ? 'تعذر تحميل أو حفظ الأهداف. أعد تحميل الأهداف المحفوظة قبل التعديل.'
                        : 'Unable to load or save goals. Reload saved goals before editing.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color:
                      context.nutriTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _reloadGoals,
                    child: Text(
                      arabic
                          ? 'إعادة المحاولة'
                          : 'Retry',
                    ),
                  ),
                ],
              ),
            ),
          )
              : !_hasLoaded || state is GoalsLoading
              ? const Center(
            child: CircularProgressIndicator(),
          )
              : SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              16,
              12,
              16,
              24,
            ),
            child: Column(
              children: [
                // No saved goals.
                if (_loadedGoals == null) ...[
                  Container(
                    width: double.infinity,
                    padding:
                    const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.nutriSurface,
                      borderRadius:
                      BorderRadius.circular(
                        14,
                      ),
                      border: Border.all(
                        color: context.nutriBorder,
                      ),
                    ),
                    child: Text(
                      arabic
                          ? 'لم تحدد أهدافك بعد. يمكنك إدخال أهدافك يدويًا وفقًا لاحتياجاتك أو إرشادات المختص.'
                          : 'You have not set your goals yet. Enter your own targets based on your needs or professional guidance.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: context
                            .nutriTextSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Daily calories.
                GoalCard(
                  title: l10n.dailyCalories,
                  valueText: displayValue(
                    dailyCaloriesValue,
                    l10n.kcalUnit,
                    rounded: true,
                  ),
                  percentage: caloriesPercent,
                  barColor:
                  LightTheme.accentOrange,
                  onEdit: () {
                    editGoalDialog(
                      l10n.dailyCalories,
                      editValue(
                        dailyCaloriesValue,
                      ),
                          (newVal) {
                        setState(() {
                          dailyCaloriesValue =
                              newVal;
                        });
                      },
                      isValid: (value) =>
                      value.round() > 0,
                    );
                  },
                ),

                const SizedBox(height: 14),

                // Protein.
                GoalCard(
                  title: l10n.protein,
                  valueText: displayValue(
                    proteinValue,
                    l10n.gramUnit,
                    rounded: true,
                  ),
                  percentage: proteinPercent,
                  barColor: context.nutriPrimary,
                  onEdit: () {
                    editGoalDialog(
                      l10n.protein,
                      editValue(proteinValue),
                          (newVal) {
                        setState(() {
                          proteinValue = newVal;
                        });
                      },
                      isValid: (value) =>
                      value.round() > 0,
                    );
                  },
                ),

                const SizedBox(height: 14),

                // Carbohydrate target.
                GoalCard(
                  title: l10n.carbs,
                  valueText: displayValue(
                    carbsValue,
                    l10n.gramUnit,
                    rounded: true,
                  ),
                  percentage: carbsPercent,
                  barColor: LightTheme.accentOrange,
                  onEdit: () {
                    editGoalDialog(
                      l10n.carbs,
                      editValue(carbsValue),
                      (newVal) {
                        setState(() {
                          carbsValue = newVal.roundToDouble();
                        });
                      },
                      isValid: (value) => value.round() > 0,
                    );
                  },
                ),

                const SizedBox(height: 14),

                // Fat target.
                GoalCard(
                  title: l10n.fat,
                  valueText: displayValue(
                    fatValue,
                    l10n.gramUnit,
                    rounded: true,
                  ),
                  percentage: fatPercent,
                  barColor: LightTheme.hydrationBlue,
                  onEdit: () {
                    editGoalDialog(
                      l10n.fat,
                      editValue(fatValue),
                      (newVal) {
                        setState(() {
                          fatValue = newVal.roundToDouble();
                        });
                      },
                      isValid: (value) => value.round() > 0,
                    );
                  },
                ),

                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    arabic
                        ? 'نسب الكربوهيدرات والدهون توضح حصتهما من هدف السعرات (حتى ١٠٠٪)، وليس الاستهلاك اليومي.'
                        : 'Carb and fat bars show their share of the calorie target (capped at 100%), not daily intake.',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.nutriTextSecondary,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // Water.
                GoalCard(
                  title: l10n.water,
                  valueText: displayValue(
                    waterValue,
                    l10n.literUnit,
                  ),
                  percentage: waterPercent,
                  barColor:
                  LightTheme.hydrationBlue,
                  onEdit: () {
                    editGoalDialog(
                      l10n.water,
                      editValue(waterValue),
                          (newVal) {
                        setState(() {
                          waterValue = newVal;
                        });
                      },
                      isValid: (value) =>
                      value >= 0.5 &&
                          value <= 4,
                    );
                  },
                ),

                const SizedBox(height: 14),

                // Target weight.
                GoalCard(
                  title: l10n.weightGoal,
                  valueText: displayValue(
                    weightValue,
                    l10n.kilograms,
                  ),
                  percentage: weightPercent,
                  barColor: context.nutriPrimary,
                  onEdit: () {
                    editGoalDialog(
                      l10n.weightGoal,
                      editValue(weightValue),
                          (newVal) {
                        setState(() {
                          weightValue = newVal;
                        });
                      },
                    );
                  },
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed:
                    saving || !_validGoals
                        ? null
                        : _saveGoals,
                    child: saving
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child:
                      CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                        : Text(
                      l10n.saveGoals,
                      style: TextStyle(
                        fontFamily:
                        'Manrope',
                        fontSize: 15,
                        fontWeight:
                        FontWeight.w600,
                        color: context
                            .nutriOnPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
