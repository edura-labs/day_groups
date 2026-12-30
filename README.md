# day_groups

Lists grouped under Today, Yesterday and dates, with headers that stick. One sliver, no dependencies.

[![CI](https://github.com/edura-labs/day_groups/actions/workflows/ci.yml/badge.svg)](https://github.com/edura-labs/day_groups/actions/workflows/ci.yml)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue.svg)](https://github.com/edura-labs/day_groups/blob/main/LICENSE)

| Headers that stick | Right after midnight |
| --- | --- |
| <img alt="The header of the day being read stays at the top until the next one pushes it away" width="240" src="https://raw.githubusercontent.com/edura-labs/day_groups/main/doc/stick_light.webp"> | <img alt="A payment goes under Today, which becomes Yesterday at midnight" width="240" src="https://raw.githubusercontent.com/edura-labs/day_groups/main/doc/midnight_light.webp"> |
| <img alt="The header of the day being read stays at the top until the next one pushes it away, in dark mode" width="240" src="https://raw.githubusercontent.com/edura-labs/day_groups/main/doc/stick_dark.webp"> | <img alt="A payment goes under Today, which becomes Yesterday at midnight, in dark mode" width="240" src="https://raw.githubusercontent.com/edura-labs/day_groups/main/doc/midnight_dark.webp"> |

```dart
CustomScrollView(
  slivers: [
    SliverDayGroups(
      items: payments, // newest first
      dateOf: (payment) => payment.createdAt,
      itemBuilder: (context, payment) => PaymentTile(payment),
    ),
  ],
)
```

## What it does

- **Groups by itself.** Give it a flat list, as it comes from the server. An item that is out of order still joins its
  day, so no header shows twice.
- **Knows the local day.** UTC times from a server go under the day the person knows.
- **Stays right.** Today becomes Yesterday at midnight, also when the list is left open or the phone was asleep.
- **Speaks the language of the app.** Dates come from Flutter's own localizations.
- **Fast with long lists.** Only the rows near the screen are built, headers too.
- **Fits in.** It is a sliver, so it works with app bars, pull to refresh and other slivers, and headers stick right
  under a pinned app bar.
- **Reads well.** Screen readers find each header once, and can jump from one to the next.

## Use

| Option | Default | What it does |
| --- | --- | --- |
| `idOf` | none | What tells an item from the others. Rows then keep their state when items come in above them |
| `separatorBuilder` | none | What goes between two items of a day, such as a divider |
| `sticky` | true | Whether the header of the day being read stays at the top |
| `headerBuilder` | text | A whole header of your own |
| `trailingBuilder` | none | Something at the end of each header, such as the total of the day |
| `headerStyle` | the theme's | Merged into the text style of the headers |
| `headerColor` | the page's | The colour behind the headers |
| `headerPadding` | 16, 12, 16, 8 | The space around the text of a header |
| `today`, `yesterday`, `tomorrow` | in English | The words for these days |
| `dateLabel` | the date | Words of your own for any day. Return null for the usual ones |
| `empty` | nothing | Shown when there are no items |
| `onEnd` | none | Called when the last item is about to be seen, to load more |
| `platform` | the theme's | Whose look the headers have |
| `now` | `DateTime.now` | Tells the time, for tests |

Both builders get a `DayGroup` with the `day`, its `label` and its `items`:

```dart
trailingBuilder: (context, group) => Text('${group.items.length} payments'),
```

The words in another language, and weekdays for the last week, with `intl`:

```dart
today: 'Aujourd’hui',
yesterday: 'Hier',
dateLabel: (context, day) {
  final ago = DateTime.now().difference(day).inDays;
  return ago > 1 && ago < 7 ? DateFormat.EEEE('fr').format(day) : null;
},
```

### With live_pages

[live_pages](https://pub.dev/packages/live_pages) loads a list page by page. Show its items under their days:

```dart
ListenableBuilder(
  listenable: pages,
  builder: (context, _) => CustomScrollView(
    slivers: [
      SliverDayGroups(
        items: pages.items,
        dateOf: (payment) => payment.createdAt,
        idOf: (payment) => payment.id,
        onEnd: pages.loadMore,
        itemBuilder: (context, payment) => PaymentTile(payment),
      ),
    ],
  ),
)
```

## Good to know

- **Items keep the order you give them.** Sort them first when they come in no order at all.
- **Give your own header a background.** Rows pass under it while it sticks.
- **Headers stick only in a list that scrolls down.** In one with `reverse: true`, set `sticky` to false.
- **For another time zone** than the one of the device, return the date there as `DateTime(year, month, day)`.
- An item that comes in at the top moves the others down, as in any list.

Works on Android, iOS, web, macOS, Windows and Linux, with Flutter 3.27 and later.
