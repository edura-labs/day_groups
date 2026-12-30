// ignore_for_file: deprecated_member_use

import 'package:day_groups/day_groups.dart';
import 'package:flutter/material.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key, this.now = DateTime.now});

  /// Tells the time. Another clock shows what happens at midnight.
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'day_groups',
        theme: ThemeData(colorSchemeSeed: Colors.deepOrange),
        darkTheme: ThemeData(colorSchemeSeed: Colors.deepOrange, brightness: Brightness.dark),
        home: HistoryPage(now: now),
      );
}

class Payment {
  const Payment(this.id, this.name, this.amount, this.at);

  final int id;
  final String name;
  final int amount;
  final DateTime at;
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.now});

  final DateTime Function() now;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  static const _names = ['Ada Obi', 'Bright Foods', 'City Power', 'Metro Rides', 'Salary', 'Tunde Bello', 'Book Nook'];

  late final _start = widget.now();
  late List<Payment> _payments = [for (var i = 0; i < 30; i++) _older(i)];

  /// Made up, the newest first. The first few are from today.
  Payment _older(int i) => Payment(
        -i,
        _names[i % _names.length],
        i % 7 == 4 ? 480000 : -(i * 37 % 90 + 10) * 100,
        DateTime(_start.year, _start.month, _start.day - (i + 1) ~/ 4, 20 - i % 4 * 3, i * 17 % 60),
      );

  void _loadMore() {
    if (_payments.length < 300) {
      setState(() => _payments = [..._payments, for (var i = 0; i < 30; i++) _older(_payments.last.id.abs() + 1 + i)]);
    }
  }

  void _pay() => setState(
        () => _payments = [Payment(_payments.first.id + 1, 'Corner Café', -2500, widget.now()), ..._payments],
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: CustomScrollView(
          slivers: [
            const SliverAppBar(title: Text('History'), pinned: true),
            SliverDayGroups(
              items: _payments,
              dateOf: (payment) => payment.at,
              idOf: (payment) => payment.id,
              now: widget.now,
              onEnd: _loadMore,
              trailingBuilder: (_, group) => Text(naira(group.items.fold(0, (sum, payment) => sum + payment.amount))),
              itemBuilder: (_, payment) => ListTile(
                leading: CircleAvatar(child: Text(payment.name[0])),
                title: Text(payment.name),
                subtitle: Text(TimeOfDay.fromDateTime(payment.at).format(context)),
                trailing: Text(naira(payment.amount), style: Theme.of(context).textTheme.bodyLarge),
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _pay,
          icon: const Icon(Icons.add),
          label: const Text('Pay'),
        ),
      );
}

/// Use `NumberFormat.currency` from package:intl in a real app.
String naira(int amount) {
  final digits = '${amount.abs()}'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  return '${amount < 0 ? '−' : '+'} ₦ $digits';
}
