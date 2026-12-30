// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoColors, CupertinoLocalizations, CupertinoTheme;
import 'package:flutter/material.dart' show MaterialLocalizations, Theme;
import 'package:flutter/widgets.dart';

import 'platform.dart';
import 'sticky.dart';

/// The items of one day.
class DayGroup<T> {
  DayGroup._(this.day, this.label, this.items);

  /// The day, as a local date without a time.
  final DateTime day;

  /// What the header says, such as "Today" or "Mon, Dec 28".
  final String label;

  /// The items of this day, in the order they were given.
  final List<T> items;
}

/// A list of items under a header for each day. Headers stick to the top until the next one pushes them away.
///
/// Goes in a [CustomScrollView]. Only the rows near the screen are built, however long the list is.
///
/// The [items] stay in the order they are given, and days come in the order of their first item, so pass them newest
/// first for a history. An item that is out of place still joins the header of its day.
class SliverDayGroups<T> extends StatefulWidget {
  /// Creates a list with a header for each day.
  const SliverDayGroups({
    super.key,
    required this.items,
    required this.dateOf,
    required this.itemBuilder,
    this.idOf,
    this.separatorBuilder,
    this.sticky = true,
    this.headerBuilder,
    this.trailingBuilder,
    this.headerStyle,
    this.headerColor,
    this.headerPadding = const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 8),
    this.today = 'Today',
    this.yesterday = 'Yesterday',
    this.tomorrow = 'Tomorrow',
    this.dateLabel,
    this.empty,
    this.onEnd,
    this.platform,
    this.now = DateTime.now,
  });

  /// The items to show.
  final List<T> items;

  /// When an item happened. UTC times are turned into local ones, so everything is under the day the person knows.
  final DateTime Function(T item) dateOf;

  /// Builds the row of an item.
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// Something that tells an item from all others, such as its id from the server. With it, a row keeps its state when
  /// items are added or removed above it.
  final Object Function(T item)? idOf;

  /// Builds what goes between two items of the same day, such as a divider.
  final WidgetBuilder? separatorBuilder;

  /// Whether the header of the day being read stays at the top.
  final bool sticky;

  /// Builds a whole header of your own. Give it a background when it is [sticky], as rows pass under it.
  final Widget Function(BuildContext context, DayGroup<T> group)? headerBuilder;

  /// Builds something at the end of each header, such as the total of the day.
  final Widget Function(BuildContext context, DayGroup<T> group)? trailingBuilder;

  /// Merged into the text style of the headers.
  final TextStyle? headerStyle;

  /// The colour behind the headers. The background of the page when null.
  final Color? headerColor;

  /// The space around the text of a header.
  final EdgeInsetsGeometry headerPadding;

  /// The header of today.
  final String today;

  /// The header of yesterday.
  final String yesterday;

  /// The header of tomorrow, for things that are planned.
  final String tomorrow;

  /// Words of your own for any day. Return null for the usual ones: [today], [yesterday], [tomorrow], or the date in the
  /// language of the app.
  final String? Function(BuildContext context, DateTime day)? dateLabel;

  /// Shown when there are no items.
  final Widget? empty;

  /// Called when the last item is about to be seen, to load more. Called again only when the number of items changes.
  final VoidCallback? onEnd;

  /// The platform whose look the headers have. The one of the theme or device when null.
  final TargetPlatform? platform;

  /// Tells the time. For tests.
  final DateTime Function() now;

  @override
  State<SliverDayGroups<T>> createState() => _SliverDayGroupsState<T>();
}

class _SliverDayGroupsState<T> extends State<SliverDayGroups<T>> {
  late final AppLifecycleListener _lifecycle;
  Timer? _midnight;
  int? _ended;

  @override
  void initState() {
    super.initState();
    // Timers stand still while a phone sleeps.
    _lifecycle = AppLifecycleListener(onResume: () => setState(_waitForMidnight));
    _waitForMidnight();
  }

  /// "Today" is wrong after midnight, also for someone who has the list open.
  void _waitForMidnight() {
    final now = widget.now();
    _midnight?.cancel();
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1).difference(now) + const Duration(seconds: 1), () {
      setState(_waitForMidnight);
    });
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  String _label(DateTime day) {
    if (widget.dateLabel?.call(context, day) case final label?) return label;
    final now = widget.now();
    // In UTC every day has 24 hours.
    final ago =
        DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
    return switch (ago) {
      0 => widget.today,
      1 => widget.yesterday,
      -1 => widget.tomorrow,
      _ => _date(context, day, withYear: day.year != now.year),
    };
  }

  List<DayGroup<T>> _groups() {
    final days = <DateTime, List<T>>{};
    for (final item in widget.items) {
      final date = widget.dateOf(item).toLocal();
      days.putIfAbsent(DateTime(date.year, date.month, date.day), () => []).add(item);
    }
    return [for (final MapEntry(key: day, value: items) in days.entries) DayGroup._(day, _label(day), items)];
  }

  Widget _header(BuildContext context, DayGroup<T> group) {
    if (widget.headerBuilder case final build?) return build(context, group);
    final apple = isApple(context, widget.platform);
    final themed = hasTheme(context);
    final theme = Theme.of(context);
    final style = themed
        ? theme.textTheme.titleSmall!.copyWith(color: theme.colorScheme.onSurfaceVariant)
        : CupertinoTheme.of(context).textTheme.textStyle.copyWith(
              fontSize: 14,
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
            );
    final trailing = widget.trailingBuilder?.call(context, group);
    return ColoredBox(
      color: widget.headerColor ??
          (themed ? theme.scaffoldBackgroundColor : CupertinoTheme.of(context).scaffoldBackgroundColor),
      child: Padding(
        padding: widget.headerPadding,
        child: DefaultTextStyle.merge(
          style: style.copyWith(fontWeight: apple ? FontWeight.w600 : FontWeight.w500).merge(widget.headerStyle),
          child: Row(
            children: [
              Expanded(child: Semantics(header: true, child: Text(group.label))),
              if (trailing != null) trailing,
            ],
          ),
        ),
      ),
    );
  }

  void _atEnd() {
    final length = widget.items.length;
    if (widget.onEnd == null || _ended == length) return;
    _ended = length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onEnd?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return SliverToBoxAdapter(child: widget.empty);
    final groups = _groups();
    // Every row: its group, and its place in it. A header has place -1.
    final rows = [
      for (final (g, group) in groups.indexed)
        for (var i = -1; i < group.items.length; i++) (g, i),
    ];
    Object keyOf((int, int) row) {
      final (g, i) = row;
      return i < 0 ? groups[g].day : (widget.idOf!(groups[g].items[i]),);
    }

    final places = widget.idOf == null ? null : {for (final (n, row) in rows.indexed) keyOf(row): n};

    Widget header(int g) => Builder(builder: (context) => _header(context, groups[g]));
    final list = SliverList(
      delegate: SliverChildBuilderDelegate(
        childCount: rows.length,
        findChildIndexCallback: places == null ? null : (key) => places[(key as ValueKey<Object>).value],
        (context, n) {
          final (g, i) = rows[n];
          if (n == rows.length - 1) _atEnd();
          Widget child;
          if (i < 0) {
            child = header(g);
          } else {
            child = widget.itemBuilder(context, groups[g].items[i]);
            if (widget.separatorBuilder case final separator? when i > 0) {
              child = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [separator(context), child],
              );
            }
          }
          return places == null ? child : KeyedSubtree(key: ValueKey<Object>(keyOf(rows[n])), child: child);
        },
      ),
    );
    if (!widget.sticky) return list;
    return StickyHeaders(rows: rows.length, rowOf: (n) => rows[n], header: header, list: list);
  }
}

/// The date in the language of the app, or in English when the app has no localizations from Flutter.
String _date(BuildContext context, DateTime day, {required bool withYear}) {
  if (Localizations.of<MaterialLocalizations>(context, MaterialLocalizations) case final words?) {
    return withYear ? words.formatShortDate(day) : words.formatMediumDate(day);
  }
  if (Localizations.of<CupertinoLocalizations>(context, CupertinoLocalizations) case final words?) {
    final date = words.datePickerMediumDate(day).trim();
    return withYear ? '$date ${words.datePickerYear(day.year)}' : date;
  }
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final date = '${months[day.month - 1]} ${day.day}';
  return withYear ? '$date, ${day.year}' : '${weekdays[day.weekday - 1]}, $date';
}
