import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/food_image_widget.dart';

import 'package:nutrivision/features/meal_history/cubit/history_cubit.dart';
import 'package:nutrivision/features/meal_history/cubit/history_state.dart';
import 'package:nutrivision/features/meal_history/widgets/meal_timeline.dart';
import 'package:nutrivision/features/meal_history/widgets/period_selector.dart';

import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/models/meal.dart';

import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:nutrivision/features/food_analysis/presentation/localization/food_localization.dart';

class MealHistoryScreen extends StatelessWidget {
  const MealHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
      sl<HistoryCubit>()..load(
        HistoryPeriod.today,
      ),
      child: const _MealHistoryView(),
    );
  }
}

class _MealHistoryView extends StatefulWidget {
  const _MealHistoryView();

  @override
  State<_MealHistoryView> createState() =>
      _MealHistoryViewState();
}

class _MealHistoryViewState
    extends State<_MealHistoryView> {
  int selectedTab = 0;

  HistoryPeriod get _period =>
      HistoryPeriod.values[selectedTab];

  String _mealTime(
      MealEntity meal,
      Locale locale,
      ) {
    final loggedAt = meal.loggedAt;

    if (loggedAt != null) {
      return DateFormat.jm(
        locale.toString(),
      ).format(
        loggedAt.toLocal(),
      );
    }

    return meal.timeLabel.trim();
  }

  String _localizedMealType(
      BuildContext context,
      String type,
      ) {
    final l10n = AppLocalizations.of(context);

    return switch (type.trim().toLowerCase()) {
      'breakfast' => l10n.breakfast,
      'lunch' => l10n.lunch,
      'dinner' => l10n.dinner,
      'snack' || 'snacks' => l10n.snacks,
      _ => type,
    };
  }

  String _mealTitle(
      Meal meal,
      String localizedType,
      ) {
    final title = meal.primaryFoodName.trim();

    if (title.isEmpty ||
        title.toLowerCase() ==
            meal.type.trim().toLowerCase()) {
      return localizedType;
    }

    return title;
  }

  DateTime? _mealDate(MealEntity meal) {
    final loggedAt = meal.loggedAt;

    if (loggedAt == null) {
      return null;
    }

    final local = loggedAt.toLocal();

    return DateTime(
      local.year,
      local.month,
      local.day,
    );
  }

  void _openMealDetails(
      BuildContext context,
      MealEntity meal,
      ) {
    if (meal.id.trim().isEmpty) {
      return;
    }

    Navigator.pushNamed(
      context,
      AppRoutes.mealDetails,
      arguments: MealDetailsArgs(
        mealId: meal.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    final arabic = locale.languageCode == 'ar';

    final numberFormat =
    NumberFormat.decimalPattern(
      locale.toString(),
    );

    final periods = [
      l10n.today,
      l10n.week,
      l10n.month,
    ];

    final canPop = Navigator.canPop(context);

    return Scaffold(
      backgroundColor: context.nutriBackground,

      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 64,
        leading: canPop
            ? Padding(
          padding:
          const EdgeInsetsDirectional.only(
            start: 16,
          ),
          child: Center(
            child: InkWell(
              onTap: () {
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
                child: Icon(
                  arabic
                      ? Icons.chevron_right
                      : Icons.chevron_left,
                  color:
                  context.nutriTextPrimary,
                ),
              ),
            ),
          ),
        )
            : null,
        title: Text(
          l10n.mealHistory,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: context.nutriTextPrimary,
          ),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          16,
          12,
          16,
          24,
        ),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            PeriodSelectorBar(
              options: periods,
              selectedIndex: selectedTab,
              onChanged: (index) {
                if (index == selectedTab) {
                  return;
                }

                setState(() {
                  selectedTab = index;
                });

                context.read<HistoryCubit>().load(
                  _period,
                );
              },
            ),

            const SizedBox(height: 16),

            BlocBuilder<HistoryCubit, HistoryState>(
              builder: (context, state) {
                if (state is HistoryLoading ||
                    state is HistoryInitial) {
                  return const Padding(
                    padding:
                    EdgeInsets.symmetric(
                      vertical: 48,
                    ),
                    child: Center(
                      child:
                      CircularProgressIndicator(),
                    ),
                  );
                }

                if (state is HistoryError) {
                  return Padding(
                    padding:
                    const EdgeInsets.symmetric(
                      vertical: 48,
                    ),
                    child: Center(
                      child: Column(
                        children: [
                          Text(
                            state.message,
                            textAlign:
                            TextAlign.center,
                            style: TextStyle(
                              color: context
                                  .nutriTextSecondary,
                            ),
                          ),

                          const SizedBox(height: 12),

                          ElevatedButton(
                            onPressed: () {
                              context
                                  .read<HistoryCubit>()
                                  .load(_period);
                            },
                            child: Text(l10n.retry),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final loaded = state as HistoryLoaded;

                final hasTarget =
                    loaded.targetCalories > 0;

                final progress = hasTarget
                    ? (
                    loaded.totalCalories /
                        loaded.targetCalories
                ).clamp(
                  0.0,
                  1.0,
                ).toDouble()
                    : 0.0;

                return Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    // Calories summary.
                    Card(
                      child: Padding(
                        padding:
                        const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              loaded.period ==
                                  HistoryPeriod.today
                                  ? l10n.dailyTotal
                                  : arabic
                                  ? 'إجمالي الفترة'
                                  : 'Period Total',
                              style: TextStyle(
                                fontSize: 14,
                                color: context
                                    .nutriTextSecondary,
                              ),
                            ),

                            const SizedBox(height: 6),

                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment:
                              AlignmentDirectional
                                  .centerStart,
                              child: Text(
                                hasTarget
                                    ? l10n.calorieProgress(
                                  numberFormat.format(
                                    loaded.totalCalories,
                                  ),
                                  numberFormat.format(
                                    loaded.targetCalories,
                                  ),
                                )
                                    : '${numberFormat.format(loaded.totalCalories)} ${l10n.kcalUnit}',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight:
                                  FontWeight.bold,
                                  color: context
                                      .nutriTextPrimary,
                                ),
                              ),
                            ),

                            const SizedBox(height: 14),

                            if (hasTarget)
                              ClipRRect(
                                borderRadius:
                                BorderRadius.circular(8),
                                child:
                                TweenAnimationBuilder<double>(
                                  tween: Tween(
                                    begin: 0,
                                    end: progress,
                                  ),
                                  duration:
                                  const Duration(
                                    milliseconds: 600,
                                  ),
                                  curve: Curves.easeOut,
                                  builder: (
                                      context,
                                      value,
                                      child,
                                      ) {
                                    return LinearProgressIndicator(
                                      value: value,
                                      minHeight: 8,
                                      backgroundColor:
                                      context.nutriBorder,
                                      valueColor:
                                      AlwaysStoppedAnimation<Color>(
                                        context.nutriPrimary,
                                      ),
                                    );
                                  },
                                ),
                              )
                            else
                              Text(
                                arabic
                                    ? 'لم يتم تحديد هدف للسعرات الحرارية.'
                                    : 'No calorie target set.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context
                                      .nutriTextSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Period heading.
                    Text(
                      periods[selectedTab].toUpperCase(),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: arabic ? 0 : 0.8,
                        color:
                        context.nutriTextPrimary,
                      ),
                    ),

                    const SizedBox(height: 12),

                    if (loaded.meals.isEmpty)
                      Padding(
                        padding:
                        const EdgeInsets.symmetric(
                          vertical: 32,
                        ),
                        child: Center(
                          child: Text(
                            l10n.noMeals,
                            style: TextStyle(
                              color: context
                                  .nutriTextSecondary,
                            ),
                          ),
                        ),
                      )
                    else
                      ...loaded.meals
                          .asMap()
                          .entries
                          .map((entry) {
                        final entity = entry.value;

                        final meal = Meal.fromEntity(
                          entity,
                        );

                        final mealType =
                        _localizedMealType(
                          context,
                          meal.type,
                        );

                        final title = _mealTitle(
                          meal,
                          mealType,
                        );

                        final subtitle = <String>[
                          if (meal.additionalFoodCount > 0)
                            meal.additionalFoodsLabel(
                              arabic: arabic,
                            ),
                          if (meal.hasFoodItems)
                            meal.itemCountLabel(
                              arabic: arabic,
                            ),
                        ].join(' • ');

                        final currentDate =
                        _mealDate(entity);

                        final previousDate =
                        entry.key > 0
                            ? _mealDate(
                          loaded.meals[
                          entry.key - 1
                          ],
                        )
                            : null;

                        final nextDate =
                        entry.key <
                            loaded.meals.length - 1
                            ? _mealDate(
                          loaded.meals[
                          entry.key + 1
                          ],
                        )
                            : null;

                        final showDate =
                            loaded.period !=
                                HistoryPeriod.today &&
                                currentDate != null &&
                                (
                                    entry.key == 0 ||
                                        previousDate != currentDate
                                );

                        final showLine =
                            entry.key <
                                loaded.meals.length - 1 &&
                                (
                                    loaded.period ==
                                        HistoryPeriod.today ||
                                        currentDate == nextDate
                                );

                        return Column(
                          key: ValueKey(
                            '${loaded.period}-${entity.id}',
                          ),
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            if (showDate)
                              Padding(
                                padding:
                                const EdgeInsets.fromLTRB(
                                  4,
                                  10,
                                  4,
                                  10,
                                ),
                                child: Text(
                                  DateFormat.yMMMd(
                                    locale.toString(),
                                  ).format(currentDate),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight:
                                    FontWeight.w700,
                                    color: context
                                        .nutriTextSecondary,
                                  ),
                                ),
                              ),

                            _AnimatedMealItem(
                              index: entry.key,
                              child: MealTimelineItem(
                                time: _mealTime(
                                  entity,
                                  locale,
                                ),

                                mealType: mealType,

                                mealTitle: title,

                                subtitle:
                                subtitle.isEmpty
                                    ? null
                                    : subtitle,

                                additionalFoods:
                                meal.additionalFoodNames,

                                calories:
                                l10n.calorieAmount(
                                  entity.totalCalories,
                                ),

                                protein:
                                '${FoodLocalization.formatNutrient(
                                  entity.exactTotalProtein,
                                  locale.toString(),
                                )} ${l10n.gramUnit} ${l10n.protein}',


                                leadingIcon: FoodImageWidget(
                                  photoBytes: meal.photoBytes,
                                  imageUrl: meal.imageUrl,
                                  assetPath: meal.assetPath,
                                  emoji: meal.displayEmoji,
                                  width: 54,
                                  height: 54,
                                  borderRadius: 14,
                                  emojiSize: 26,
                                  fit: meal.isCommercialCover
                                      ? BoxFit.contain
                                      : BoxFit.cover,
                                  backgroundColor: context.nutriIconTint,
                                ),


                                showLine: showLine,

                                onTap:
                                entity.id.trim().isEmpty
                                    ? null
                                    : () {
                                  _openMealDetails(
                                    context,
                                    entity,
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      }),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// Animated meal item.
class _AnimatedMealItem extends StatelessWidget {
  final int index;
  final Widget child;

  const _AnimatedMealItem({
    required this.index,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(
        begin: 0,
        end: 1,
      ),
      duration: Duration(
        milliseconds:
        350 + index.clamp(0, 10).toInt() * 60,
      ),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(
              0,
              12 * (1 - value),
            ),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
