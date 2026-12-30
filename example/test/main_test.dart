import 'package:day_groups_example/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() => testWidgets('a payment goes under today and counts in its total', (tester) async {
      await tester.pumpWidget(ExampleApp(now: () => DateTime(2026, 12, 30, 21)));
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('− ₦ 14,100'), findsOneWidget);
      await tester.tap(find.text('Pay'));
      await tester.pumpAndSettle();
      expect(find.text('Corner Café'), findsOneWidget);
      expect(find.text('− ₦ 16,600'), findsOneWidget);
      for (var i = 0; i < 12; i++) {
        await tester.fling(find.byType(CustomScrollView), const Offset(0, -600), 3000);
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('Oct'), findsWidgets);
    });
