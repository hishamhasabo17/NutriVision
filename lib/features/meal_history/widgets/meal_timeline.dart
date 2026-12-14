
import 'package:flutter/material.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';

class MealTimelineItem extends StatelessWidget {
  final String time;
  final String mealType;
  final String mealTitle;
  final String calories;
  final String protein;
  final Widget leadingIcon;
  final bool showLine;
  final VoidCallback? onTap;

  final String? subtitle;
  final String? additionalFoods;

  const MealTimelineItem({
    super.key,
    required this.time,
    required this.mealType,
    required this.mealTitle,
    required this.calories,
    required this.protein,
    required this.leadingIcon,
    this.showLine = true,
    this.onTap,
    this.subtitle,
    this.additionalFoods,
  });

  // Keep AM / PM and Arabic time periods
  // on a separate line.
  String _formatTimelineTime(String value) {
    final normalized = value
        .trim()
        .replaceAll(RegExp(r'[\u200E\u200F\u061C]'), '');

    return normalized.replaceFirstMapped(
      RegExp(
        r'\s*(AM|PM|ص|م)$',
        caseSensitive: false,
      ),
          (match) => '\n${match.group(1)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.nutriTextSecondary;
    final primary = context.nutriTextPrimary;

    final hasDistinctTitle =
        mealTitle.trim().isNotEmpty &&
            mealTitle.trim().toLowerCase() !=
                mealType.trim().toLowerCase();

    final title = hasDistinctTitle
        ? mealTitle
        : mealType;

    final hasSubtitle =
        subtitle?.trim().isNotEmpty ?? false;

    final formattedTime = _formatTimelineTime(
      time,
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.stretch,
        children: [
          // Timeline and formatted meal time.
          SizedBox(
            width: 44,
            child: Column(
              children: [
                if (formattedTime.isNotEmpty)
                  for (final part
                  in formattedTime.split('\n'))
                    if (part.trim().isNotEmpty)
                      SizedBox(
                        width: double.infinity,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            part.trim(),
                            textDirection:
                            TextDirection.ltr,
                            textAlign:
                            TextAlign.center,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.4,
                              color: muted,
                            ),
                          ),
                        ),
                      ),

                const SizedBox(height: 6),

                if (showLine)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      color: context.nutriBorder,
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Meal card.
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(
                bottom: 12,
              ),
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  borderRadius:
                  BorderRadius.circular(16),
                  child: Padding(
                    padding:
                    const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      mainAxisAlignment:
                      MainAxisAlignment.center,
                      children: [
                        Row(
                          crossAxisAlignment:
                          CrossAxisAlignment.center,
                          children: [
                            // Food image.
                            SizedBox(
                              width: 54,
                              height: 54,
                              child: ClipRRect(
                                borderRadius:
                                BorderRadius.circular(
                                  14,
                                ),
                                child: leadingIcon,
                              ),
                            ),

                            const SizedBox(width: 10),

                            // Meal type and food name.
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  if (hasDistinctTitle) ...[
                                    Text(
                                      mealType,
                                      maxLines: 1,
                                      overflow:
                                      TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: muted,
                                      ),
                                    ),

                                    const SizedBox(
                                      height: 3,
                                    ),
                                  ],

                                  Text(
                                    title,
                                    maxLines: 2,
                                    overflow:
                                    TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight:
                                      FontWeight.w700,
                                      color: primary,
                                    ),
                                  ),

                                  // Additional food items.
                                  if (hasSubtitle) ...[
                                    const SizedBox(
                                      height: 4,
                                    ),

                                    Tooltip(
                                      message:
                                      additionalFoods ??
                                          subtitle!,
                                      child: Text(
                                        subtitle!,
                                        maxLines: 2,
                                        overflow:
                                        TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight:
                                          FontWeight.w600,
                                          color:
                                          context.nutriPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            // Meal details navigation.
                            if (onTap != null) ...[
                              const SizedBox(width: 4),

                              Icon(
                                Icons.chevron_right_rounded,
                                textDirection:
                                Directionality.of(context),
                                color: muted,
                                size: 18,
                              ),
                            ],
                          ],
                        ),

                        const SizedBox(height: 10),

                        Divider(
                          height: 1,
                          color: context.nutriBorder,
                        ),

                        const SizedBox(height: 10),

                        // Nutrition information.
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                calories,
                                maxLines: 2,
                                overflow:
                                TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight:
                                  FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                            ),

                            const SizedBox(width: 8),

                            Flexible(
                              child: Text(
                                protein,
                                textAlign: TextAlign.end,
                                maxLines: 2,
                                overflow:
                                TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight:
                                  FontWeight.w600,
                                  color:
                                  context.nutriPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}