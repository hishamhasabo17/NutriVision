
import 'package:flutter/material.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:nutrivision/l10n/app_localizations.dart';

class GoalCard extends StatelessWidget {
  final String title;
  final String valueText;
  final int percentage;
  final Color barColor;
  final VoidCallback? onEdit;

  const GoalCard({
    super.key,
    required this.title,
    required this.valueText,
    required this.percentage,
    required this.barColor,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final locale =
    Localizations.localeOf(context).toString();

    final progress = (percentage / 100.0)
        .clamp(0.0, 1.0)
        .toDouble();

    final percentageText =
    NumberFormat.percentPattern(locale)
        .format(progress);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Goal information
            Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13,
                          color: context.nutriTextSecondary,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        valueText,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: context.nutriTextPrimary,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // Edit goal button
                if (onEdit != null)
                  Tooltip(
                    message: l10n.editGoal(title),
                    child: InkWell(
                      onTap: onEdit,
                      borderRadius:
                      BorderRadius.circular(8),
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: context.nutriPrimary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 12),

            // Goal progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: context.nutriBorder,
                valueColor:
                AlwaysStoppedAnimation<Color>(
                  barColor,
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Localized percentage
            Text(
              percentageText,
              textAlign: TextAlign.start,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 12,
                color: context.nutriTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
