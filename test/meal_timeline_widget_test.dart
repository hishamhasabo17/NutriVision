
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/meal_history/widgets/meal_timeline.dart';

void main() {
  Widget buildTimeline({
    String time = '12:02 PM',
    String mealType = 'Lunch',
    String mealTitle = 'Apple',
    String? subtitle,
    String? additionalFoods,
    bool showLine = false,
    VoidCallback? onTap,
    TextDirection direction = TextDirection.ltr,
    Brightness brightness = Brightness.light,
  }) {
    return MaterialApp(
      theme: ThemeData(
        brightness: brightness,
      ),
      home: Scaffold(
        body: Directionality(
          textDirection: direction,
          child: Center(
            child: SizedBox(
              width: 340,
              child: MealTimelineItem(
                time: time,
                mealType: mealType,
                mealTitle: mealTitle,
                calories: '506 kcal',
                protein: '26g protein',
                leadingIcon: const Icon(
                  Icons.restaurant,
                  key: Key('food-image'),
                ),
                subtitle: subtitle,
                additionalFoods: additionalFoods,
                showLine: showLine,
                onTap: onTap,
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('MealTimelineItem', () {
    testWidgets(
      'renders food name and nutrition values',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(),
        );

        expect(find.text('Apple'), findsOneWidget);
        expect(find.text('Lunch'), findsOneWidget);
        expect(find.text('506 kcal'), findsOneWidget);
        expect(
          find.text('26g protein'),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders the supplied food image widget',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(),
        );

        expect(
          find.byKey(const Key('food-image')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PM appears separately from the time',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(time: '12:02 PM'),
        );

        expect(find.text('12:02'), findsOneWidget);
        expect(find.text('PM'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AM appears separately from the time',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(time: '8:15 AM'),
        );

        expect(find.text('8:15'), findsOneWidget);
        expect(find.text('AM'), findsOneWidget);
      },
    );

    testWidgets(
      'time works when AM or PM has no space',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(time: '12:02PM'),
        );

        expect(find.text('12:02'), findsOneWidget);
        expect(find.text('PM'), findsOneWidget);
      },
    );

    testWidgets(
      '24-hour time remains unchanged',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(time: '14:30'),
        );

        expect(find.text('14:30'), findsOneWidget);
      },
    );

    testWidgets(
      'Arabic evening time works in RTL layout',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(
            time: '١٢:٠٢ م',
            mealType: 'الغداء',
            mealTitle: 'تفاح',
            direction: TextDirection.rtl,
          ),
        );

        expect(find.text('١٢:٠٢'), findsOneWidget);
        expect(find.text('م'), findsOneWidget);
        expect(find.text('تفاح'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Arabic morning time works in RTL layout',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(
            time: '٨:١٥ ص',
            direction: TextDirection.rtl,
          ),
        );

        expect(find.text('٨:١٥'), findsOneWidget);
        expect(find.text('ص'), findsOneWidget);
      },
    );

    testWidgets(
      'empty meal time does not cause errors',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(time: ''),
        );

        expect(find.text('Apple'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'duplicate meal title is displayed only once',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(
            mealType: 'Lunch',
            mealTitle: 'Lunch',
          ),
        );

        expect(find.text('Lunch'), findsOneWidget);
      },
    );

    testWidgets(
      'additional food information is displayed',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(
            subtitle: '+2 more foods • 3 items',
            additionalFoods: 'Banana • Tuna',
          ),
        );

        expect(
          find.text('+2 more foods • 3 items'),
          findsOneWidget,
        );

        expect(
          find.byTooltip('Banana • Tuna'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'meal card invokes its navigation callback',
          (tester) async {
        int tapCount = 0;

        await tester.pumpWidget(
          buildTimeline(
            onTap: () => tapCount++,
          ),
        );

        await tester.tap(find.text('Apple'));
        await tester.pump();

        expect(tapCount, 1);
      },
    );

    testWidgets(
      'navigation arrow appears for actionable meals',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(onTap: () {}),
        );

        expect(
          find.byIcon(Icons.chevron_right_rounded),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'navigation arrow is hidden without callback',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(),
        );

        expect(
          find.byIcon(Icons.chevron_right_rounded),
          findsNothing,
        );
      },
    );

    testWidgets(
      'long food names do not overflow narrow cards',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(
            mealTitle:
            'Very Long Food Name With Multiple Ingredients',
            subtitle: '+5 more foods • 6 items',
            onTap: () {},
            showLine: true,
          ),
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'meal card renders in dark mode',
          (tester) async {
        await tester.pumpWidget(
          buildTimeline(
            brightness: Brightness.dark,
            subtitle: '+2 more foods',
          ),
        );

        expect(find.text('Apple'), findsOneWidget);
        expect(
          find.text('+2 more foods'),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );
  });
}
