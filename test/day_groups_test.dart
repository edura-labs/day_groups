// ignore_for_file: deprecated_member_use

import 'dart:math';

import 'package:day_groups/day_groups.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

typedef Item = ({int id, DateTime at});

final noon = DateTime(2026, 12, 30, 12);

/// [perDay] items a day, newest first.
List<Item> history(int days, int perDay) => [
      for (var d = 0; d < days; d++)
        for (var i = 0; i < perDay; i++) (id: d * perDay + i, at: DateTime(2026, 12, 30 - d, 11, i)),
    ];

void main() {
  late ScrollController scroll;
  setUp(() => scroll = ScrollController());

  Widget list(
    List<Item> items, {
    DateTime Function()? now,
    List<Widget> before = const [],
    Widget Function(BuildContext, Item)? itemBuilder,
    Widget Function(BuildContext, DayGroup<Item>)? headerBuilder,
    Widget Function(BuildContext, DayGroup<Item>)? trailingBuilder,
    Object Function(Item)? idOf,
    bool sticky = true,
    bool reverse = false,
    WidgetBuilder? separatorBuilder,
    String? Function(BuildContext, DateTime)? dateLabel,
    VoidCallback? onEnd,
    Widget? empty,
  }) =>
      Scaffold(
        body: CustomScrollView(
          controller: scroll,
          reverse: reverse,
          slivers: [
            ...before,
            SliverDayGroups<Item>(
              items: items,
              dateOf: (item) => item.at,
              itemBuilder: itemBuilder ?? (_, item) => SizedBox(height: 50, child: Text('Item ${item.id}')),
              // 40 high, to count with.
              headerBuilder: headerBuilder ??
                  (trailingBuilder == null
                      ? (_, group) =>
                          Container(height: 40, color: const Color(0xFFFFFFFF), child: Text('H ${group.label}'))
                      : null),
              trailingBuilder: trailingBuilder,
              idOf: idOf,
              sticky: sticky,
              separatorBuilder: separatorBuilder,
              dateLabel: dateLabel,
              onEnd: onEnd,
              empty: empty,
              now: now ?? () => noon,
            ),
          ],
        ),
      );

  Finder shown(String text) => find.text(text).hitTestable(at: Alignment.topLeft);
  double top(WidgetTester tester, String text) => tester.getTopLeft(shown(text).first).dy;

  testWidgets('puts items under Today, Yesterday and dates', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: list([
        (id: 0, at: DateTime(2026, 12, 31, 1)),
        (id: 1, at: DateTime(2026, 12, 30, 23, 59)),
        (id: 2, at: DateTime(2026, 12, 30)),
        (id: 3, at: DateTime(2026, 12, 29, 23, 59)),
        (id: 4, at: DateTime(2026, 12, 28)),
        (id: 5, at: DateTime(2025, 12, 30)),
        (id: 6, at: DateTime(2026, 12, 30, 5)), // late, and still under its day
      ]),
    ));
    final texts = tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).toList();
    expect(texts, [
      'H Tomorrow', 'Item 0', 'H Today', 'Item 1', 'Item 2', 'Item 6', 'H Yesterday', 'Item 3', //
      'H Mon, Dec 28', 'Item 4', 'H Dec 30, 2025', 'Item 5',
    ]);
  });

  testWidgets('a UTC time goes under the local day', (tester) async {
    final local = DateTime(2026, 12, 30, 0, 30);
    await tester.pumpWidget(MaterialApp(home: list([(id: 0, at: local.toUtc())])));
    expect(find.text('H Today'), findsOneWidget);
  });

  testWidgets('the header sticks, and the next one pushes it away', (tester) async {
    await tester.pumpWidget(MaterialApp(home: list(history(30, 5)))); // 290 a day
    expect(find.text('H Today'), findsOneWidget);
    for (final (offset, today, yesterday) in [(100.0, 0.0, 190.0), (250.0, 0.0, 40.0), (270.0, -20.0, 20.0)]) {
      scroll.jumpTo(offset);
      await tester.pump();
      expect(tester.getTopLeft(find.text('H Today').last).dy, today, reason: '$offset');
      expect(top(tester, 'H Yesterday'), yesterday, reason: '$offset');
    }
    scroll.jumpTo(290);
    await tester.pump();
    expect(top(tester, 'H Yesterday'), 0);
    scroll.jumpTo(300);
    await tester.pump();
    expect(top(tester, 'H Yesterday'), 0);
    scroll.jumpTo(100);
    await tester.pump();
    expect(top(tester, 'H Today'), 0);
  });

  testWidgets('sticks right after a jump and at any offset', (tester) async {
    final items = history(300, 7);
    await tester
        .pumpWidget(MaterialApp(home: list(items, dateLabel: (_, day) => '${day.year}-${day.month}-${day.day}')));
    final random = Random(3);
    for (var n = 0; n < 60; n++) {
      final offset = random.nextDouble() * 390 * 290;
      scroll.jumpTo(offset);
      await tester.pump();
      final day = items[offset ~/ 390 * 7].at;
      final header = find.text('H ${day.year}-${day.month}-${day.day}').last;
      expect(tester.getTopLeft(header).dy, moreOrLessEquals(min(0, 350 - offset % 390)), reason: '$offset');
    }
  });

  testWidgets('builds only what is near the screen', (tester) async {
    var built = 0;
    final items = history(1000, 10);
    await tester.pumpWidget(MaterialApp(
      home: list(items, itemBuilder: (_, item) {
        built++;
        return SizedBox(height: 50, child: Text('Item ${item.id}'));
      }),
    ));
    expect(built, lessThan(25));
    built = 0;
    for (var i = 1; i <= 10; i++) {
      scroll.jumpTo(i * 10.0);
      await tester.pump();
    }
    expect(built, lessThan(5));
  });

  testWidgets('sticks under a pinned app bar', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: list(history(9, 5), before: const [
        SliverAppBar(pinned: true, toolbarHeight: 60, title: Text('History')),
        SliverToBoxAdapter(child: SizedBox(height: 100)),
      ]),
    ));
    expect(top(tester, 'H Today'), 160);
    scroll.jumpTo(100);
    await tester.pump();
    expect(top(tester, 'H Today'), 60);
    scroll.jumpTo(200);
    await tester.pump();
    expect(top(tester, 'H Today'), 60);
    scroll.jumpTo(100 + 290 - 20);
    await tester.pump();
    expect((tester.getTopLeft(find.text('H Today').last).dy, top(tester, 'H Yesterday')), (40, 80));
  });

  testWidgets('the last header leaves with the last item', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CustomScrollView(controller: scroll, slivers: [
          SliverDayGroups<Item>(
            items: history(1, 3),
            dateOf: (item) => item.at,
            now: () => noon,
            itemBuilder: (_, item) => SizedBox(height: 50, child: Text('Item ${item.id}')),
            headerBuilder: (_, group) => SizedBox(height: 40, child: Text(group.label)),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 2000)),
        ]),
      ),
    ));
    scroll.jumpTo(170);
    await tester.pump();
    expect(tester.getTopLeft(find.text('Today').last).dy, -20);
    scroll.jumpTo(400);
    await tester.pump();
    expect(find.text('Today').hitTestable(), findsNothing);
  });

  testWidgets('a stuck header takes taps, and the row under it does not', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: list(
        history(5, 5),
        itemBuilder: (_, item) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => taps.add('row'),
          child: const SizedBox(height: 50),
        ),
        headerBuilder: (_, group) => SizedBox(
          height: 40,
          child: Row(children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps.add(group.label),
              child: const SizedBox(width: 100, height: 40),
            ),
          ]),
        ),
      ),
    ));
    scroll.jumpTo(100);
    await tester.pump();
    await tester.tapAt(const Offset(50, 20));
    await tester.tapAt(const Offset(400, 20));
    await tester.tapAt(const Offset(400, 60));
    expect(taps, ['Today', 'row']);
  });

  testWidgets('says Yesterday after midnight, also when left open', (tester) async {
    var now = DateTime(2026, 12, 30, 23, 59);
    await tester.pumpWidget(MaterialApp(home: list([(id: 0, at: noon)], now: () => now)));
    expect(find.text('H Today'), findsOneWidget);
    now = DateTime(2026, 12, 31, 0, 0, 1);
    await tester.pump(const Duration(seconds: 62));
    expect(find.text('H Yesterday'), findsOneWidget);
    now = DateTime(2027, 1, 2, 9);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('H Dec 30, 2026'), findsOneWidget);
  });

  testWidgets('a stuck header changes with its group', (tester) async {
    Widget app(List<Item> items) => MaterialApp(
          home: list(items,
              headerBuilder: (_, group) => SizedBox(height: 40, child: Text('${group.items.length} items'))),
        );
    await tester.pumpWidget(app(history(1, 30)));
    scroll.jumpTo(500);
    await tester.pump();
    expect(find.text('30 items'), findsOneWidget);
    await tester.pumpWidget(app(history(1, 31)));
    expect(find.text('31 items'), findsOneWidget);
    await tester.pumpWidget(app(const []));
    expect(find.textContaining('items'), findsNothing);
  });

  testWidgets('rows keep their state when others come in above them', (tester) async {
    Widget app(List<Item> items) => MaterialApp(
          home: list(items, idOf: (item) => item.id, itemBuilder: (_, item) => TextField(key: ValueKey('f${item.id}'))),
        );
    await tester.pumpWidget(app(history(2, 2)));
    await tester.enterText(find.byKey(const ValueKey('f1')), 'typed');
    await tester.pumpWidget(app([(id: 99, at: DateTime(2026, 12, 31)), (id: 98, at: noon), ...history(2, 2)]));
    final field = tester.widget<EditableText>(
      find.descendant(of: find.byKey(const ValueKey('f1')), matching: find.byType(EditableText)),
    );
    expect(field.controller.text, 'typed');
  });

  testWidgets('separators go between items of a day only', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: list(history(2, 3), separatorBuilder: (_) => const Divider(height: 1)),
    ));
    expect(find.byType(Divider), findsNWidgets(4));
    expect(tester.getSize(find.byType(Divider).first).width, 800);
  });

  testWidgets('asks for more once per length', (tester) async {
    var asked = 0;
    await tester.pumpWidget(MaterialApp(home: list(history(9, 9), onEnd: () => asked++)));
    expect(asked, 0);
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    scroll.jumpTo(scroll.position.maxScrollExtent - 10);
    await tester.pumpAndSettle();
    expect(asked, 1);
    await tester.pumpWidget(MaterialApp(home: list(history(18, 9), onEnd: () => asked++)));
    await tester.pumpAndSettle();
    expect(asked, 1);
    for (var i = 0; i < 3; i++) {
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(asked, 2);
  });

  testWidgets('screen readers find each header once, as a header', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(home: list(history(9, 5), trailingBuilder: (_, group) => const Text('Total'))));
    scroll.jumpTo(30);
    await tester.pump();
    expect(find.text('Today'), findsNWidgets(2));
    expect(find.semantics.byLabel(RegExp('Today')), findsOne);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Yesterday\nTotal')).getSemanticsData().hasFlag(SemanticsFlag.isHeader),
      isTrue,
    );
    semantics.dispose();
  });

  testWidgets('the default header has the colours of the page', (tester) async {
    Color behind() =>
        tester.widget<ColoredBox>(find.ancestor(of: find.text('Today'), matching: find.byType(ColoredBox)).first).color;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(scaffoldBackgroundColor: const Color(0xFF123456)),
      home: list(history(1, 1), trailingBuilder: (_, __) => const SizedBox()),
    ));
    expect(behind(), const Color(0xFF123456));
  }, variant: TargetPlatformVariant.all());

  testWidgets('works in a CupertinoApp, and with no localizations at all', (tester) async {
    Widget sliver(DateTime at) => CustomScrollView(slivers: [
          SliverDayGroups<Item>(
            items: [(id: 0, at: at), (id: 1, at: DateTime(2025, 2, 3))],
            dateOf: (item) => item.at,
            itemBuilder: (_, item) => Text('${item.id}'),
            now: () => noon,
          ),
        ]);
    await tester.pumpWidget(CupertinoApp(home: sliver(DateTime(2026, 12, 20))));
    expect(find.text('Sun Dec 20'), findsOneWidget);
    expect(find.text('Mon Feb 3 2025'), findsOneWidget);
    await tester.pumpWidget(WidgetsApp(
      color: const Color(0xFF000000),
      builder: (_, __) => sliver(DateTime(2026, 12, 20)),
    ));
    expect(find.text('Sun, Dec 20'), findsOneWidget);
    expect(find.text('Feb 3, 2025'), findsOneWidget);
  });

  testWidgets('shows what it is given when there is nothing, and works in reverse without sticking', (tester) async {
    await tester.pumpWidget(MaterialApp(home: list(const [], empty: const Text('Nothing yet'))));
    expect(find.text('Nothing yet'), findsOneWidget);
    await tester.pumpWidget(MaterialApp(home: list(history(2, 2), sticky: false, reverse: true)));
    expect(find.text('H Today'), findsOneWidget);
  });
}
