import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:nutrivision/core/constants/app_colors.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/food_image_widget.dart';
import 'package:nutrivision/l10n/app_localizations.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../meal_tracking/models/meal.dart';
import 'package:nutrivision/features/food_analysis/presentation/localization/food_localization.dart';


bool _isArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

Color _track(BuildContext context) => context.nutriBorder;

Color _muted(BuildContext context) => context.nutriTextSecondary;


class LangToggle extends StatelessWidget {
  final bool arabic;
  final ValueChanged<bool> onChanged;

  const LangToggle({
    super.key,
    required this.arabic,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: theme.cardTheme.color ??
              theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: context.nutriBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LanguageButton(
              title: 'EN',
              selected: !arabic,
              onTap: () {
                if (arabic) onChanged(false);
              },
            ),
            _LanguageButton(
              title: 'AR',
              selected: arabic,
              onTap: () {
                if (!arabic) onChanged(true);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageButton extends StatelessWidget {
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageButton({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: selected
                ? context.nutriPrimary
                : Colors.transparent,
            borderRadius: BorderRadius.circular(25),
          ),
          child: Text(
            title,
            style: TextStyle(
              color: selected
                  ? context.nutriOnPrimary
                  : _muted(context),
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}



class CaloriesCard extends StatelessWidget {
  final int kcal;
  final int goal;

  const CaloriesCard({
    super.key,
    required this.kcal,
    required this.goal,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final arabic = _isArabic(context);

    final hasGoal = goal > 0;

    final progress = hasGoal
        ? (kcal / goal).clamp(0.0, 1.0)
        : 0.0;

    final muted = _muted(context);

    final remaining = math.max(0, goal - kcal);

    final unit = arabic ? 'سعرة' : 'kcal';

    return AppCard(
      padding: const EdgeInsets.all(22),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            height: 140,
            child: CustomPaint(
              painter: _RingPainter(
                progress: progress,
                color: context.nutriPrimary,
                trackColor: _track(context),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatNumber(kcal),
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasGoal
                          ? '/ ${_formatNumber(goal)} $unit'
                          : unit,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 22),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.calories,
                  style: TextStyle(
                    fontSize: 14,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  !hasGoal
                      ? (
                      arabic
                          ? 'لم يتم تحديد هدف'
                          : 'No goal set'
                  )
                      : (
                      arabic
                          ? 'متبقي $remaining سعرة حرارية'
                          : '$remaining kcal remaining'
                  ),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accentOrange,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  !hasGoal
                      ? (
                      arabic
                          ? 'يتم عرض استهلاكك الفعلي فقط'
                          : 'Showing your recorded intake'
                  )
                      : kcal <= goal
                      ? (
                      arabic
                          ? 'أنت على المسار الصحيح'
                          : 'On track for your goal'
                  )
                      : (
                      arabic
                          ? 'تجاوزت هدفك اليومي'
                          : 'Goal exceeded'
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    color: muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _formatNumber(int n) {
    final s = n.toString();
    final buf = StringBuffer();

    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) {
        buf.write(',');
      }

      buf.write(s[i]);
    }

    return buf.toString();
  }
}



class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;

  _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 13.0;

    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final radius = (size.width - strokeWidth) / 2;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    paint.color = trackColor;

    canvas.drawCircle(center, radius, paint);

    paint.color = color;

    canvas.drawArc(
      Rect.fromCircle(
        center: center,
        radius: radius,
      ),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress ||
          old.color != color ||
          old.trackColor != trackColor;
}

// Macronutrients Card


class MacroCard extends StatelessWidget {
  final String label;
  final double value;
  final double goal;
  final Color color;

  const MacroCard({
    super.key,
    required this.label,
    required this.value,
    required this.goal,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final arabic = _isArabic(context);

    final hasGoal = goal.isFinite && goal > 0;

    final progress = hasGoal
        ? (value / goal).clamp(0.0, 1.0)
        : 0.0;

    final unit = arabic ? 'جم' : 'g';

    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        12,
        14,
        12,
        14,
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment:
              AlignmentDirectional.centerStart,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: _muted(context),
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment:
            AlignmentDirectional.centerStart,
            child: Text(
              hasGoal
                  ? '${value.toStringAsFixed(0)} / '
                  '${goal.toStringAsFixed(0)} $unit'
                  : '${value.toStringAsFixed(0)} $unit',
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          const SizedBox(height: 10),

          if (hasGoal)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: _track(context),
                valueColor:
                AlwaysStoppedAnimation<Color>(
                  color,
                ),
              ),
            )
          else
            Text(
              arabic ? 'الهدف غير محدد' : 'No target',
              style: TextStyle(
                fontSize: 11,
                color: _muted(context),
              ),
            ),
        ],
      ),
    );
  }
}





class MealTile extends StatelessWidget {
  final Meal meal;
  final VoidCallback? onTap;

  const MealTile({
    super.key,
    required this.meal,
    this.onTap,
  });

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

  String _localizedMealName(
      BuildContext context,
      ) {
    if (meal.foodNames.isNotEmpty) {
      return meal.primaryFoodName;
    }

    if (!_isArabic(context)) {
      return meal.name;
    }

    return switch (meal.name.trim().toLowerCase()) {
      'protein oatmeal' =>
      'شوفان غني بالبروتين',
      'grilled chicken bowl' =>
      'طبق دجاج مشوي',
      'tuna potato bowl' =>
      'طبق تونة وبطاطس',
      _ => meal.name,
    };
  }

  @override
  Widget build(BuildContext context) {
    final muted = _muted(context);
    final arabic = _isArabic(context);
    final l10n = AppLocalizations.of(context);

    final calorieUnit = arabic ? 'سعرة' : 'kcal';
    final gramUnit = arabic ? 'جم' : 'g';

    final mealType = _localizedMealType(
      context,
      meal.type,
    );

    final mealName = _localizedMealName(
      context,
    );

    final hasDistinctName =
        mealName.trim().isNotEmpty &&
            mealName.trim().toLowerCase() !=
                mealType.trim().toLowerCase() &&
            mealName.trim().toLowerCase() !=
                meal.type.trim().toLowerCase();

    final title = hasDistinctName
        ? mealName
        : mealType;

    final additionalLabel =
    meal.additionalFoodsLabel(
      arabic: arabic,
    );

    final metadata = <String>[
      if (meal.hasFoodItems)
        meal.itemCountLabel(
          arabic: arabic,
        ),
      if (meal.time.trim().isNotEmpty)
        meal.time,
    ].join(' • ');

    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AppCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [

              if (meal.photoBytes != null &&
                  meal.photoBytes!.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(
                    Uint8List.fromList(meal.photoBytes!),
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => FoodImageWidget(
                      imageUrl: meal.imageUrl,
                      assetPath: meal.assetPath,
                      emoji: meal.displayEmoji,
                      width: 60,
                      height: 60,
                      borderRadius: 14,
                    ),
                  ),
                )
              else
                FoodImageWidget(
                  imageUrl: meal.imageUrl,
                  assetPath: meal.assetPath,
                  emoji: meal.displayEmoji,
                  width: 60,
                  height: 60,
                  borderRadius: 14,
                  emojiSize: 28,
                  fit: meal.isCommercialCover
                      ? BoxFit.contain
                      : BoxFit.cover,
                  backgroundColor:
                  context.nutriPrimary.withValues(alpha: 0.10),
                ),


              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    if (hasDistinctName) ...[
                      Text(
                        mealType,
                        maxLines: 1,
                        overflow:
                        TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: muted,
                          fontWeight:
                          FontWeight.w500,
                        ),
                      ),

                      const SizedBox(height: 3),
                    ],

                    Text(
                      title,
                      maxLines: 2,
                      overflow:
                      TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight:
                        FontWeight.w700,
                        fontSize: 15,
                        height: 1.25,
                      ),
                    ),

                    if (additionalLabel.isNotEmpty) ...[
                      const SizedBox(height: 3),

                      Tooltip(
                        message:
                        meal.additionalFoodNames ??
                            additionalLabel,
                        child: Text(
                          additionalLabel,
                          maxLines: 2,
                          overflow:
                          TextOverflow.ellipsis,
                          style: TextStyle(
                            color:
                            context.nutriPrimary,
                            fontWeight:
                            FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],

                    if (metadata.isNotEmpty) ...[
                      const SizedBox(height: 4),

                      Text(
                        metadata,
                        maxLines: 2,
                        overflow:
                        TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(width: 8),

              ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 100,
                ),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${meal.kcal} $calorieUnit',
                        style: const TextStyle(
                          fontWeight:
                          FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),

                    const SizedBox(height: 6),

                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${FoodLocalization.formatNutrient(
                          meal.protein,
                          Localizations.localeOf(context).toString(),
                        )} '
                            '$gramUnit ${l10n.protein}',
                        style: TextStyle(
                          color:
                          context.nutriPrimary,
                          fontWeight:
                          FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (onTap != null) ...[
                const SizedBox(width: 4),

                Icon(
                  Icons.chevron_right_rounded,
                  textDirection:
                  Directionality.of(context),
                  color: muted,
                  size: 20,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}





class WaterBar extends StatelessWidget {
  final double water;
  final double goal;
  final VoidCallback onTap;

  const WaterBar({
    super.key,
    required this.water,
    required this.goal,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final arabic = _isArabic(context);

    final unit = arabic ? 'لتر' : 'L';

    final hasGoal = goal.isFinite && goal > 0;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        decoration: BoxDecoration(
          color: AppColors.hydrationBlue.withValues(
            alpha: isDark ? 0.18 : 0.12,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            const Text(
              '💧',
              style: TextStyle(fontSize: 16),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    arabic
                        ? 'شرب المياه'
                        : 'Water intake',
                    style: const TextStyle(
                      color: AppColors.hydrationBlue,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  if (!hasGoal)
                    Text(
                      arabic
                          ? 'الهدف غير محدد'
                          : 'No target set',
                      style: TextStyle(
                        color: _muted(context),
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            Text(
              hasGoal
                  ? '${water.toStringAsFixed(2)} $unit / '
                  '${goal.toStringAsFixed(1)} $unit'
                  : '${water.toStringAsFixed(2)} $unit',
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                color: AppColors.hydrationBlue,
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
              ),
            ),

            const SizedBox(width: 8),

            const Icon(
              Icons.add_circle_outline,
              color: AppColors.hydrationBlue,
              size: 21,
            ),
          ],
        ),
      ),
    );
  }
}
